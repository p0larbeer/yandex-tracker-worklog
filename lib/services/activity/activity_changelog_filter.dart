import '../../core/utils/worklog_grouping.dart';
import '../../models/issue_changelog_entry.dart';
import '../../models/issue_ref.dart';
import 'activity_author.dart';

/// Поля, которые Tracker часто обновляет вместе со списанием.
const worklogSideEffectFieldIds = {
  'spent',
  'spentEstimate',
  'originalEstimation',
  'estimation',
};

/// События списания в changelog привязаны к дате записи, не к `start`.
bool isWorklogChangelogType(String type) {
  switch (type) {
    case 'IssueWorklogAdded':
    case 'IssueWorklogUpdated':
    case 'IssueWorklogRemoved':
      return true;
    default:
      return false;
  }
}

/// `IssueUpdated` только по spent/estimate — побочный эффект списания.
bool isWorklogSideEffectUpdate(IssueChangelogEntry e) {
  if (e.type != 'IssueUpdated') return false;
  if (e.fieldIds.isEmpty) return false;
  return e.fieldIds.every(worklogSideEffectFieldIds.contains);
}

/// Не считать активностью день записи списания / шум spent.
bool isWorklogDerivedChangelogEvent(IssueChangelogEntry e) {
  return isWorklogChangelogType(e.type) || isWorklogSideEffectUpdate(e);
}

List<IssueChangelogEntry> filterMyEventsInRange(
  Iterable<IssueChangelogEntry> events, {
  required Set<String> identities,
  required DateTime fromDay,
  required DateTime toDay,
  String timezone = 'Europe/Moscow',
  IssueRef? fallbackIssue,
}) {
  final from = DateTime(fromDay.year, fromDay.month, fromDay.day);
  final to = DateTime(toDay.year, toDay.month, toDay.day);
  final out = <IssueChangelogEntry>[];
  for (final e in events) {
    if (isWorklogDerivedChangelogEvent(e)) continue;
    if (!matchesAuthor(e.updatedBy, identities)) continue;
    final day = calendarDayForStart(e.updatedAt, timezone: timezone);
    if (day.isBefore(from) || day.isAfter(to)) continue;
    if (e.issue == null && fallbackIssue != null) {
      out.add(
        IssueChangelogEntry(
          id: e.id,
          self: e.self,
          issue: fallbackIssue,
          updatedAt: e.updatedAt,
          updatedBy: e.updatedBy,
          type: e.type,
          fieldIds: e.fieldIds,
        ),
      );
    } else {
      out.add(e);
    }
  }
  return out;
}
