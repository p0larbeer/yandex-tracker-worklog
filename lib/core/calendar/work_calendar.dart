import 'holiday_transfers.dart';

/// Тип календарного дня для статусов недели/дня.
enum DayKind {
  workday,
  weekend,
  holiday,
}

extension DayKindX on DayKind {
  bool get isNonWorking => this != DayKind.workday;

  String get shortLabel => switch (this) {
        DayKind.workday => 'рабочий',
        DayKind.weekend => 'выходной',
        DayKind.holiday => 'праздник',
      };
}

/// Календарь рабочих/нерабочих дней (выходные недели + праздники РФ).
class WorkCalendar {
  const WorkCalendar({
    this.weekendWeekdays = defaultWeekendWeekdays,
    this.useRussianHolidays = true,
    this.transfers = HolidayTransfers.empty,
  });

  /// По умолчанию суббота и воскресенье (`DateTime.weekday`: 6, 7).
  static const Set<int> defaultWeekendWeekdays = {
    DateTime.saturday,
    DateTime.sunday,
  };

  /// Дни недели, считающиеся выходными (1=пн … 7=вс).
  final Set<int> weekendWeekdays;

  /// Учитывать нерабочие праздничные дни РФ (+ известные переносы).
  final bool useRussianHolidays;

  /// Переносы/мосты (bundled / cache / remote).
  final HolidayTransfers transfers;

  DayKind kindOf(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    if (useRussianHolidays && isRussianHoliday(d)) {
      return DayKind.holiday;
    }
    // Сокращённый день из производственного календаря — всегда рабочий
    // (в т.ч. суббота при переносе выходного, напр. 20.02.2027).
    if (useRussianHolidays && isPreHoliday(d)) {
      return DayKind.workday;
    }
    if (weekendWeekdays.contains(d.weekday)) {
      return DayKind.weekend;
    }
    return DayKind.workday;
  }

  bool isNonWorking(DateTime day) => kindOf(day).isNonWorking;

  /// Официальные праздники ст. 112 ТК РФ + переносы.
  bool isRussianHoliday(DateTime day) {
    final d = DateTime(day.year, day.month, day.day);
    return russianHolidayDates(d.year).contains(d);
  }

  Set<DateTime> russianHolidayDates(int year) {
    final base = <DateTime>{
      for (var day = 1; day <= 8; day++) DateTime(year, 1, day),
      DateTime(year, 2, 23),
      DateTime(year, 3, 8),
      DateTime(year, 5, 1),
      DateTime(year, 5, 9),
      DateTime(year, 6, 12),
      DateTime(year, 11, 4),
    };
    final extras = transfers.byYear[year];
    if (extras != null) {
      for (final e in extras) {
        base.add(DateTime(year, e.$1, e.$2));
      }
    }
    return base;
  }

  /// Сокращённый день по списку производственного календаря (−1 ч).
  bool isPreHoliday(DateTime day) {
    if (!useRussianHolidays) return false;
    final d = DateTime(day.year, day.month, day.day);
    final days = transfers.shortenedByYear[d.year];
    if (days == null || days.isEmpty) return false;
    return days.contains((d.month, d.day));
  }

  /// Дневная норма с учётом предпраздничного сокращения (−1 ч).
  double normHoursFor(DateTime day, double dailyNorm) {
    if (isPreHoliday(day)) {
      final shortened = dailyNorm - 1;
      return shortened < 0 ? 0 : shortened;
    }
    return dailyNorm;
  }
}

/// Семантика бейджа для темы (без сравнения русских строк в UI).
enum DayStatusTone {
  /// Выходной / праздник — нейтральный outline.
  muted,

  /// Норма часов ровно закрыта (в допуске).
  success,

  /// Больше дневной нормы.
  overtime,

  /// Рабочий день без списаний.
  empty,

  /// Часы есть, но меньше нормы.
  warning,
}

/// Статус бейджа дня: календарь + фактически списанные часы.
class DayStatus {
  const DayStatus({
    required this.kind,
    required this.label,
    required this.tone,
  });

  final DayKind kind;
  final String label;
  final DayStatusTone tone;

  /// Нужен ли акцент нормы (не muted).
  bool get emphasizeNorm => tone != DayStatusTone.muted;

  factory DayStatus.resolve({
    required DayKind kind,
    required double hours,
    required double norm,
  }) {
    if (kind.isNonWorking) {
      if (hours == 0) {
        return DayStatus(
          kind: kind,
          label: kind == DayKind.holiday ? 'праздник' : 'выходной',
          tone: DayStatusTone.muted,
        );
      }
      return DayStatus(
        kind: kind,
        label: kind == DayKind.holiday ? 'праздник' : 'нерабочий',
        tone: DayStatusTone.muted,
      );
    }
    if (hours == 0) {
      return const DayStatus(
        kind: DayKind.workday,
        label: 'пусто',
        tone: DayStatusTone.empty,
      );
    }
    if (hours > norm + 0.01) {
      final over = hours - norm;
      final overLabel = over == over.roundToDouble()
          ? '+${over.toInt()} ч'
          : '+${over.toStringAsFixed(1)} ч';
      return DayStatus(
        kind: DayKind.workday,
        label: 'сверхнорма $overLabel',
        tone: DayStatusTone.overtime,
      );
    }
    if (hours >= norm - 0.01) {
      return const DayStatus(
        kind: DayKind.workday,
        label: 'норма',
        tone: DayStatusTone.success,
      );
    }
    final remaining = norm - hours;
    final rem = remaining == remaining.roundToDouble()
        ? '${remaining.toInt()} ч'
        : '${remaining.toStringAsFixed(1)} ч';
    return DayStatus(
      kind: DayKind.workday,
      label: 'ещё $rem',
      tone: DayStatusTone.warning,
    );
  }
}
