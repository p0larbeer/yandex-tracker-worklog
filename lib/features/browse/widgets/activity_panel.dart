import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/calendar/holiday_transfers.dart';
import '../../../core/calendar/work_calendar.dart';
import '../../../core/config/settings_providers.dart';
import '../../../core/ui/api_error_pane.dart';
import '../../../core/ui/near_end_scroll.dart';
import '../../../services/activity/activity.dart';
import '../../day/log_form_page.dart';
import '../../week/week_providers.dart';
import '../../week/widgets/week_day_row.dart';
import '../activity_providers.dart';

/// Вкладка «Активность»: лента списаний по `start`, без навигации по неделям.
class ActivityPanel extends ConsumerWidget {
  const ActivityPanel({super.key});

  Future<void> _openLog(
    BuildContext context,
    WidgetRef ref,
    ActivityIssueItem item,
    DateTime day,
  ) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => LogFormPage(
          day: day,
          existing: item.editTarget,
          initialIssueKey: item.editTarget == null ? item.issue.key : null,
        ),
      ),
    );
    if (changed == true) {
      await ref.read(activityFeedProvider.notifier).refresh();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(activityFeedProvider);

    return async.when(
      loading: () => const Center(child: CircularProgressIndicator()),
      error: (e, _) => ApiErrorPane(
        message: activityErrorMessage(e),
        onRetry: () => ref.read(activityFeedProvider.notifier).refresh(),
        emphasizeSettings: e is ActivityNotConfiguredException ||
            e is ActivityAuthorRequiredException,
      ),
      data: (feed) => _ActivityFeedList(
        feed: feed,
        onLog: (item, day) => _openLog(context, ref, item, day),
        onRefresh: () => ref.read(activityFeedProvider.notifier).refresh(),
        onLoadMore: () => ref.read(activityFeedProvider.notifier).loadMore(),
      ),
    );
  }
}

class _ActivityFeedList extends StatefulWidget {
  const _ActivityFeedList({
    required this.feed,
    required this.onLog,
    required this.onRefresh,
    required this.onLoadMore,
  });

  final ActivityFeedState feed;
  final Future<void> Function(ActivityIssueItem item, DateTime day) onLog;
  final Future<void> Function() onRefresh;
  final Future<void> Function() onLoadMore;

  @override
  State<_ActivityFeedList> createState() => _ActivityFeedListState();
}

class _ActivityFeedListState extends State<_ActivityFeedList> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final feed = widget.feed;
    final days = feed.days;

    return NearEndScrollListener(
      onNearEnd: () {
        widget.onLoadMore();
      },
      builder: (context, controller) {
        return ScrollConfiguration(
          behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
          child: RefreshIndicator(
            onRefresh: widget.onRefresh,
            child: days.isEmpty
                ? ListView(
                    controller: controller,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.all(24),
                    children: [
                      const SizedBox(height: 48),
                      Icon(
                        Icons.timeline_outlined,
                        size: 48,
                        color: theme.colorScheme.outline,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Пока нет активности за последние дни.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyLarge,
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Создание, комментарии, статусы — по дню события; '
                        'списания — по дате работы (start). '
                        'Прокрутите вниз, чтобы подгрузить раньше.',
                        textAlign: TextAlign.center,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  )
                : ListView.builder(
                    controller: controller,
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                    itemCount: days.length + 1,
                    itemBuilder: (context, index) {
                      if (index == days.length) {
                        return _FeedFooter(
                          loadingMore: feed.loadingMore,
                          enriching: feed.enriching,
                          hasMore: feed.hasMore,
                          error: feed.error,
                          onRetry: widget.onLoadMore,
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _ActivityDayBlock(
                          group: days[index],
                          onLog: widget.onLog,
                        ),
                      );
                    },
                  ),
          ),
        );
      },
    );
  }
}

class _FeedFooter extends StatelessWidget {
  const _FeedFooter({
    required this.loadingMore,
    required this.enriching,
    required this.hasMore,
    required this.error,
    required this.onRetry,
  });

  final bool loadingMore;
  final bool enriching;
  final bool hasMore;
  final Object? error;
  final Future<void> Function() onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (loadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          children: [
            Text(
              activityErrorMessage(error!),
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.error,
              ),
            ),
            TextButton(onPressed: onRetry, child: const Text('Повторить')),
          ],
        ),
      );
    }
    if (enriching) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
            const SizedBox(width: 10),
            Text(
              'Догружаем активность…',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      );
    }
    if (!hasMore) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Text(
          'Дальше списаний нет',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      );
    }
    return const SizedBox(height: 24);
  }
}

class _ActivityDayBlock extends ConsumerStatefulWidget {
  const _ActivityDayBlock({
    required this.group,
    required this.onLog,
  });

  final ActivityDayGroup group;
  final Future<void> Function(ActivityIssueItem item, DateTime day) onLog;

  @override
  ConsumerState<_ActivityDayBlock> createState() => _ActivityDayBlockState();
}

class _ActivityDayBlockState extends ConsumerState<_ActivityDayBlock> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final group = widget.group;
    final settings = ref.watch(settingsProvider).asData?.value;
    final dailyNorm = settings?.dailyNormHours ?? 8;
    final calendar = WorkCalendar(
      weekendWeekdays:
          settings?.weekendWeekdays ?? WorkCalendar.defaultWeekendWeekdays,
      useRussianHolidays: settings?.useRussianHolidays ?? true,
      transfers: ref.watch(holidayTransfersProvider).asData?.value ??
          HolidayTransfers.empty,
    );
    final tasks = group.issues
        .map(
          (i) => i.loggedHours > 0
              ? '${i.issue.key} (${formatHours(i.loggedHours)})'
              : i.issue.key,
        )
        .join(', ');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WeekDayRow(
          day: group.day,
          hours: group.loggedHours,
          norm: calendar.normHoursFor(group.day, dailyNorm),
          tasks: tasks,
          kind: calendar.kindOf(group.day),
          expanded: _expanded,
          onTap: () => setState(() => _expanded = !_expanded),
        ),
        if (_expanded) ...[
          const SizedBox(height: 8),
          ...group.issues.map(
            (item) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _ActivityIssueTile(
                item: item,
                onLog: () => widget.onLog(item, group.day),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class _ActivityIssueTile extends StatelessWidget {
  const _ActivityIssueTile({
    required this.item,
    required this.onLog,
  });

  final ActivityIssueItem item;
  final VoidCallback onLog;

  Uri? get _issueUri {
    final key = item.issue.key.trim();
    if (key.isEmpty) return null;
    return Uri.parse('https://tracker.yandex.ru/$key');
  }

  Future<void> _openIssue() async {
    final uri = _issueUri;
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final display = item.issue.display.trim();
    final title = display.isNotEmpty && display != item.issue.key
        ? display
        : null;
    final uri = _issueUri;

    return Material(
      color: scheme.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (uri != null)
                        Flexible(
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: Tooltip(
                              message: uri.toString(),
                              waitDuration: const Duration(milliseconds: 400),
                              child: InkWell(
                                onTap: _openIssue,
                                mouseCursor: SystemMouseCursors.click,
                                borderRadius: BorderRadius.circular(4),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 2,
                                    horizontal: 2,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Flexible(
                                        child: Text(
                                          item.issue.key,
                                          overflow: TextOverflow.ellipsis,
                                          style: theme.textTheme.labelLarge
                                              ?.copyWith(
                                            color: scheme.primary,
                                            fontWeight: FontWeight.w600,
                                            decoration:
                                                TextDecoration.underline,
                                            decorationColor: scheme.primary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Icon(
                                        Icons.open_in_new,
                                        size: 14,
                                        color: scheme.primary,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        )
                      else
                        Flexible(
                          child: Text(
                            item.issue.key,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelLarge?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      if (item.loggedHours > 0) ...[
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Text(
                            formatHours(item.loggedHours),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w800,
                              color: scheme.onPrimaryContainer,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  if (title != null) ...[
                    const SizedBox(height: 4),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (item.editTarget != null)
              OutlinedButton(
                onPressed: onLog,
                child: const Text('Изменить'),
              )
            else
              FilledButton(
                onPressed: onLog,
                child: const Text('Списать'),
              ),
          ],
        ),
      ),
    );
  }
}
