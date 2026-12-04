import 'package:flutter/material.dart';

import '../../../core/calendar/work_calendar.dart';
import '../../../core/theme/app_theme.dart';
import '../week_providers.dart';

/// Строка дня на неделе / в активности: часы, статус нормы, сводка задач.
///
/// [expanded] == null — режим навигации (шеврон вправо).
/// иначе — режим раскрытия списка (шеврон вниз / вправо).
class WeekDayRow extends StatelessWidget {
  const WeekDayRow({
    super.key,
    required this.day,
    required this.hours,
    required this.norm,
    required this.tasks,
    required this.kind,
    this.onTap,
    this.expanded,
  });

  final DateTime day;
  final double hours;
  final double norm;
  final String tasks;
  final DayKind kind;
  final VoidCallback? onTap;

  /// `null` — переход; иначе состояние раскрытия.
  final bool? expanded;

  bool get _isToday {
    final now = DateTime.now();
    return day.year == now.year &&
        day.month == now.month &&
        day.day == now.day;
  }

  IconData get _trailingIcon {
    if (expanded == true) return Icons.expand_more;
    return Icons.chevron_right;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final status = DayStatus.resolve(kind: kind, hours: hours, norm: norm);
    final semantic = AppSemanticColors.of(context);
    final today = _isToday;

    final Color statusColor = switch (status.tone) {
      DayStatusTone.muted => theme.colorScheme.outline,
      DayStatusTone.success => semantic.success,
      DayStatusTone.overtime => semantic.warning,
      DayStatusTone.empty => theme.colorScheme.error,
      DayStatusTone.warning => semantic.warning,
    };

    return Material(
      elevation: 0,
      color: today
          ? theme.colorScheme.primaryContainer.withValues(alpha: 0.35)
          : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: today
              ? theme.colorScheme.primary
              : theme.colorScheme.outlineVariant,
          width: today ? 1.5 : 1,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        mouseCursor: onTap == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            formatDayLabel(day),
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: today ? theme.colorScheme.primary : null,
                            ),
                          ),
                        ),
                        if (today) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary,
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              'сегодня',
                              style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onPrimary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  Text(
                    formatHours(hours),
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      status.label,
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (onTap != null) ...[
                    const SizedBox(width: 4),
                    Icon(
                      _trailingIcon,
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 6),
              Text(
                tasks,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
