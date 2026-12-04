import 'package:flutter/material.dart';

import '../week_providers.dart';

/// Итого часов за неделю (+ опциональная подпись).
class WeekSummaryBar extends StatelessWidget {
  const WeekSummaryBar({
    super.key,
    required this.weekTotal,
    this.fetched,
    this.shown,
    this.subtitle,
  });

  final double weekTotal;

  /// Для worklog: загружено по createdAt (если нет [subtitle]).
  final int? fetched;

  /// Для worklog: записей в диапазоне start (если нет [subtitle]).
  final int? shown;

  /// Явная подпись; иначе собирается из [shown]/[fetched].
  final String? subtitle;

  String get _resolvedSubtitle {
    if (subtitle != null) return subtitle!;
    final s = shown;
    final f = fetched;
    if (s != null && f != null) {
      return 'Записей в диапазоне start: $s (загружено по createdAt: $f)';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sub = _resolvedSubtitle;
    return Material(
      color: theme.colorScheme.primaryContainer.withValues(alpha: 0.45),
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            Icon(Icons.timelapse, color: theme.colorScheme.primary),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Итого за неделю: ${formatHours(weekTotal)}',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (sub.isNotEmpty)
                    Text(
                      sub,
                      style: theme.textTheme.bodySmall,
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
