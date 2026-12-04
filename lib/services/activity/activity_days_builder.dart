import '../../core/utils/iso_duration.dart';
import '../../core/utils/worklog_grouping.dart';
import '../../models/issue_changelog_entry.dart';
import '../../models/issue_ref.dart';
import '../../models/worklog_entry.dart';
import 'activity_models.dart';

/// День активности = день события changelog (и/или день `start` списания).
/// Часы на тикет в дне — только worklog с `start` в этот день.
List<ActivityDayGroup> buildActivityDays(
  Iterable<IssueChangelogEntry> myEvents, {
  required Map<DateTime, WorklogDayBucket> worklogByDay,
  String timezone = 'Europe/Moscow',
}) {
  final byDay = <DateTime, Map<String, IssueRef>>{};

  for (final e in myEvents) {
    final issue = e.issue;
    if (issue == null || issue.key.trim().isEmpty) continue;
    final day = calendarDayForStart(e.updatedAt, timezone: timezone);
    final key = issue.key.trim().toUpperCase();
    byDay.putIfAbsent(day, () => {})[key] = issue;
  }

  for (final bucket in worklogByDay.values) {
    final map = byDay.putIfAbsent(bucket.day, () => {});
    for (final entry in bucket.entries) {
      final key = entry.issue.key.trim().toUpperCase();
      if (key.isEmpty) continue;
      map.putIfAbsent(key, () => entry.issue);
    }
  }

  final days = byDay.keys.toList()..sort((a, b) => b.compareTo(a));
  final groups = <ActivityDayGroup>[];
  for (final day in days) {
    final issuesMap = byDay[day]!;
    final bucket = worklogByDay[day];
    final byIssueEntries = <String, List<WorklogEntry>>{};
    if (bucket != null) {
      for (final entry in bucket.entries) {
        final k = entry.issue.key.trim().toUpperCase();
        byIssueEntries.putIfAbsent(k, () => []).add(entry);
      }
    }

    final items = <ActivityIssueItem>[];
    final keys = issuesMap.keys.toList()..sort();
    for (final key in keys) {
      final issue = issuesMap[key]!;
      final entries = byIssueEntries[key] ?? const <WorklogEntry>[];
      final minutes = entries.fold<int>(
        0,
        (sum, e) => sum + IsoDuration.parseToMinutes(e.duration),
      );
      items.add(
        ActivityIssueItem(
          issue: issue,
          loggedHours: minutes / 60.0,
          editTarget: pickEditTarget(entries),
        ),
      );
    }
    groups.add(ActivityDayGroup(day: day, issues: items));
  }
  return groups;
}

/// Совместимость со старыми тестами: только worklog.
List<ActivityDayGroup> buildActivityDaysFromWorklog(
  Map<DateTime, WorklogDayBucket> worklogByDay,
) {
  return buildActivityDays(
    const [],
    worklogByDay: worklogByDay,
  );
}

WorklogEntry? pickEditTarget(List<WorklogEntry> entries) {
  if (entries.isEmpty) return null;
  if (entries.length == 1) return entries.first;
  final sorted = List<WorklogEntry>.from(entries)
    ..sort((a, b) {
      final aAt = a.updatedAt ?? a.createdAt ?? a.start;
      final bAt = b.updatedAt ?? b.createdAt ?? b.start;
      return aAt.compareTo(bAt);
    });
  return sorted.last;
}
