import 'package:flutter/material.dart';

/// Навигация по недельному периоду: ← диапазон → + кнопка «сегодня».
class WeekHeader extends StatelessWidget {
  const WeekHeader({
    super.key,
    required this.label,
    required this.onPrev,
    required this.onNext,
    required this.onToday,
    this.todayLabel = 'Текущая неделя',
    this.prevTooltip = 'Предыдущая неделя',
    this.nextTooltip = 'Следующая неделя',
  });

  final String label;
  final VoidCallback? onPrev;
  final VoidCallback? onNext;
  final VoidCallback? onToday;
  final String todayLabel;
  final String prevTooltip;
  final String nextTooltip;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 0,
      color: Theme.of(context).colorScheme.surfaceContainerLowest,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: [
            IconButton(
              tooltip: prevTooltip,
              onPressed: onPrev,
              icon: const Icon(Icons.chevron_left),
            ),
            Expanded(
              child: Column(
                children: [
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  TextButton(
                    onPressed: onToday,
                    child: Text(todayLabel),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: nextTooltip,
              onPressed: onNext,
              icon: const Icon(Icons.chevron_right),
            ),
          ],
        ),
      ),
    );
  }
}
