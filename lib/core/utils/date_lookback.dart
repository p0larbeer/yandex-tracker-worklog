/// Календарный день без времени (локальные y/m/d).
DateTime calendarDayKey(DateTime value) =>
    DateTime(value.year, value.month, value.day);

/// Порция lookback «ещё pageDays назад» с потолком [maxLookbackDays] от [anchorTo].
class LookbackPage {
  const LookbackPage({
    required this.rangeStart,
    required this.rangeEnd,
    required this.hasMore,
  });

  final DateTime rangeStart;
  final DateTime rangeEnd;

  /// Можно ли запросить ещё более старую порцию после этой.
  final bool hasMore;
}

/// Следующее (или первое) окно дней назад.
///
/// [loadedFrom] — самый старый уже загруженный день; для первой порции
/// передать `null` и [anchorTo] = «сегодня» (или иной верхний край).
///
/// `null` — подгружать больше нечего (упёрлись в [maxLookbackDays]).
LookbackPage? nextLookbackRange({
  required DateTime anchorTo,
  DateTime? loadedFrom,
  required int pageDays,
  required int maxLookbackDays,
}) {
  final anchor = calendarDayKey(anchorTo);
  final oldestAllowed =
      anchor.subtract(Duration(days: maxLookbackDays));
  final days = pageDays < 1 ? 1 : pageDays;

  final DateTime rangeEnd;
  if (loadedFrom == null) {
    rangeEnd = anchor;
  } else {
    rangeEnd = calendarDayKey(loadedFrom).subtract(const Duration(days: 1));
  }

  if (rangeEnd.isBefore(oldestAllowed)) {
    return null;
  }

  var rangeStart = rangeEnd.subtract(Duration(days: days - 1));
  if (rangeStart.isBefore(oldestAllowed)) {
    rangeStart = oldestAllowed;
  }

  final hitLimit = !rangeStart.isAfter(oldestAllowed);
  return LookbackPage(
    rangeStart: rangeStart,
    rangeEnd: rangeEnd,
    hasMore: !hitLimit,
  );
}

/// Сохраняет первый элемент с каждым ключом (порядок входа).
List<T> mergeUniqueBy<T, K>(Iterable<T> items, K Function(T item) keyOf) {
  final seen = <K>{};
  final out = <T>[];
  for (final item in items) {
    if (!seen.add(keyOf(item))) continue;
    out.add(item);
  }
  return out;
}
