String formatQueryDay(DateTime day) {
  final y = day.year.toString().padLeft(4, '0');
  final m = day.month.toString().padLeft(2, '0');
  final d = day.day.toString().padLeft(2, '0');
  return '$y-$m-$d';
}

String buildActivityCandidateQuery({
  required DateTime fromDay,
  required DateTime toDay,
  String queuePrefix = '',
}) {
  final from = formatQueryDay(fromDay);
  final to = formatQueryDay(toDay);
  final queue = queuePrefix.trim();
  final queueClause = queue.isEmpty ? '' : 'Queue: $queue ';
  return '${queueClause}Updated: $from..$to AND '
      '(Assignee: me() OR Author: me() OR "Comment Author": me() OR '
      'modifier: me() OR Related: me()) '
      '"Sort By": Updated DESC';
}

String buildCreatedByMeQuery({
  required DateTime fromDay,
  required DateTime toDay,
  String queuePrefix = '',
}) {
  final from = formatQueryDay(fromDay);
  final to = formatQueryDay(toDay);
  final queue = queuePrefix.trim();
  final queueClause = queue.isEmpty ? '' : 'Queue: $queue ';
  return '${queueClause}Author: me() Created: $from..$to '
      '"Sort By": Created DESC';
}
