import '../../core/config/app_settings.dart';
import '../../core/utils/async_pool.dart';
import '../../core/utils/worklog_grouping.dart';
import '../../features/worklog/worklog_pending.dart';
import '../../models/issue_changelog_entry.dart';
import '../../models/issue_ref.dart';
import '../tracker_api.dart';
import '../worklog_service.dart';
import 'activity_author.dart';
import 'activity_changelog_filter.dart';
import 'activity_days_builder.dart';
import 'activity_models.dart';
import 'activity_queries.dart';

/// Активность = явные следы учётки в задаче за день:
/// создание, комментарии, статусы, правки полей и т.п. (день события changelog).
///
/// Списания в день активности попадают **только** через worklog API по полю
/// `start` (не через IssueWorklog* в changelog — там дата записи, не работы).
/// Часы / «Изменить» — списания с `start` в этот календарный день.
///
/// Загрузка двухфазная: [loadWorklogBase] (быстро) → [enrichWithChangelog].
class ActivityService {
  ActivityService(this._api, this._worklogs);

  final TrackerApiClient _api;
  final WorklogService _worklogs;

  /// Размер порции ленты (worklog дешёвый; changelog догружается фоном).
  static const int pageDays = 14;
  static const _candidatePerPage = 50;
  static const _maxCandidatePages = 4;
  static const _changelogConcurrency = 10;

  /// Myself + worklog → дни по `start` без changelog (быстрый первый кадр).
  Future<ActivityRangeBase> loadWorklogBase(
    AppSettings settings, {
    required DateTime rangeStart,
    required DateTime rangeEnd,
    PendingWorklogs pending = const PendingWorklogs(),
  }) async {
    final fromDay =
        DateTime(rangeStart.year, rangeStart.month, rangeStart.day);
    final toDay = DateTime(rangeEnd.year, rangeEnd.month, rangeEnd.day);
    final timezone = settings.timezone;

    final myselfFuture = _api.fetchMyself(settings);
    final worklogFuture = _worklogs.loadForStartRange(
      settings,
      rangeStart: fromDay,
      rangeEnd: toDay,
    );
    final myself = await myselfFuture;
    final worklogResult = await worklogFuture;

    final identities = authorIdentities(
      login: settings.login,
      myselfId: myself.id,
      extras: [
        myself.login,
        myself.uid,
        myself.email,
        myself.passportUid,
        myself.cloudUid,
      ],
    );

    final worklogEntries = applyPendingWorklogs(
      worklogResult.filteredByStart,
      pending,
      fromDay: fromDay,
      toDay: toDay,
      timezone: timezone,
    );
    final worklogByDay = groupWorklogsByStartDay(
      worklogEntries,
      timezone: timezone,
    );

    final days = buildActivityDays(
      const [],
      worklogByDay: worklogByDay,
      timezone: timezone,
    );

    return ActivityRangeBase(
      fromDay: fromDay,
      toDay: toDay,
      timezone: timezone,
      identities: identities,
      worklogEntries: worklogEntries,
      worklogByDay: worklogByDay,
      chunk: ActivityFeedChunk(
        rangeStart: fromDay,
        rangeEnd: toDay,
        days: days,
        entryCount: worklogEntries.length,
      ),
    );
  }

  /// Кандидаты + changelog → полные дни активности на базе [base].
  Future<ActivityFeedChunk> enrichWithChangelog(
    AppSettings settings,
    ActivityRangeBase base,
  ) async {
    final candidates = await _loadCandidates(
      settings,
      fromDay: base.fromDay,
      toDay: base.toDay,
      extraIssues: base.worklogEntries.map((e) => e.issue),
    );

    final stopBefore = base.fromDay.subtract(const Duration(days: 1));
    final myEvents = <IssueChangelogEntry>[];
    var failures = 0;

    final results = await mapWithConcurrency(
      candidates,
      _changelogConcurrency,
      (issue) async {
        try {
          final events = await _api.listChangelog(
            settings,
            issue.key,
            stopBefore: stopBefore,
          );
          return (issue: issue, events: events, error: null);
        } catch (e) {
          return (issue: issue, events: <IssueChangelogEntry>[], error: e);
        }
      },
    );

    for (final r in results) {
      if (r.error != null) {
        failures++;
        continue;
      }
      myEvents.addAll(
        filterMyEventsInRange(
          r.events,
          identities: base.identities,
          fromDay: base.fromDay,
          toDay: base.toDay,
          timezone: base.timezone,
          fallbackIssue: r.issue,
        ),
      );
    }

    final days = buildActivityDays(
      myEvents,
      worklogByDay: base.worklogByDay,
      timezone: base.timezone,
    );

    return ActivityFeedChunk(
      rangeStart: base.fromDay,
      rangeEnd: base.toDay,
      days: days,
      entryCount: base.worklogEntries.length,
      changelogFailures: failures,
    );
  }

  /// Полная загрузка диапазона (worklog + changelog), без промежуточного UI.
  Future<ActivityFeedChunk> loadRange(
    AppSettings settings, {
    required DateTime rangeStart,
    required DateTime rangeEnd,
    PendingWorklogs pending = const PendingWorklogs(),
  }) async {
    final base = await loadWorklogBase(
      settings,
      rangeStart: rangeStart,
      rangeEnd: rangeEnd,
      pending: pending,
    );
    return enrichWithChangelog(settings, base);
  }

  Future<List<IssueRef>> _loadCandidates(
    AppSettings settings, {
    required DateTime fromDay,
    required DateTime toDay,
    Iterable<IssueRef> extraIssues = const [],
  }) async {
    final all = <IssueRef>[];
    final seen = <String>{};

    void addIssue(IssueRef issue) {
      final key = issue.key.trim().toUpperCase();
      if (key.isEmpty || !seen.add(key)) return;
      all.add(issue);
    }

    for (final issue in extraIssues) {
      addIssue(issue);
    }

    for (final query in [
      buildActivityCandidateQuery(
        fromDay: fromDay,
        toDay: toDay,
        queuePrefix: settings.queuePrefix,
      ),
      buildCreatedByMeQuery(
        fromDay: fromDay,
        toDay: toDay,
        queuePrefix: settings.queuePrefix,
      ),
    ]) {
      try {
        for (var page = 1; page <= _maxCandidatePages; page++) {
          final result = await _api.searchIssuesByQuery(
            settings,
            query: query,
            page: page,
            perPage: _candidatePerPage,
          );
          for (final issue in result.issues) {
            addIssue(issue);
          }
          final totalPages = result.totalPages;
          if (totalPages != null) {
            if (page >= totalPages) break;
          } else if (result.issues.length < _candidatePerPage) {
            break;
          }
        }
      } catch (_) {
        // Один из запросов может упасть — остальные источники остаются.
      }
    }
    return all;
  }
}
