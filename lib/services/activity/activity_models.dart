import '../../core/utils/worklog_grouping.dart';
import '../../models/issue_ref.dart';
import '../../models/worklog_entry.dart';

/// Тикет в дне активности (+ списание на этот день по `start`, если есть).
class ActivityIssueItem {
  const ActivityIssueItem({
    required this.issue,
    required this.loggedHours,
    this.editTarget,
  });

  final IssueRef issue;
  final double loggedHours;
  final WorklogEntry? editTarget;

  bool get hasLogged => editTarget != null || loggedHours > 0;
}

class ActivityDayGroup {
  const ActivityDayGroup({
    required this.day,
    required this.issues,
  });

  final DateTime day;
  final List<ActivityIssueItem> issues;

  double get loggedHours =>
      issues.fold<double>(0, (sum, i) => sum + i.loggedHours);
}

/// Порция ленты активности за календарный диапазон.
class ActivityFeedChunk {
  const ActivityFeedChunk({
    required this.rangeStart,
    required this.rangeEnd,
    required this.days,
    required this.entryCount,
    this.changelogFailures = 0,
  });

  final DateTime rangeStart;
  final DateTime rangeEnd;

  /// Дни с активностью (не пустые), новые сверху.
  final List<ActivityDayGroup> days;
  final int entryCount;
  final int changelogFailures;
}

/// Быстрая база диапазона (myself + worklog) до тяжёлого changelog.
class ActivityRangeBase {
  const ActivityRangeBase({
    required this.fromDay,
    required this.toDay,
    required this.timezone,
    required this.identities,
    required this.worklogEntries,
    required this.worklogByDay,
    required this.chunk,
  });

  final DateTime fromDay;
  final DateTime toDay;
  final String timezone;
  final Set<String> identities;
  final List<WorklogEntry> worklogEntries;
  final Map<DateTime, WorklogDayBucket> worklogByDay;

  /// Дни только по списаниям (`start`) — можно показать сразу.
  final ActivityFeedChunk chunk;
}
