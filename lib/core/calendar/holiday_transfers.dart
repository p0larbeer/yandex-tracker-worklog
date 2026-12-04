import 'dart:convert';

/// Производственный календарь: переносы/мосты и предпраздничные дни по годам.
///
/// Данные — в `calendar/holiday_transfers.json` (asset / URL / кэш).
/// Предпраздничные дни задаются явно в `shortened` (не «день до праздника»).
class HolidayTransfers {
  const HolidayTransfers({
    required this.byYear,
    this.shortenedByYear = const {},
    this.updated,
  });

  /// Доп. нерабочие дни (переносы / мосты): месяц, день.
  final Map<int, Set<(int, int)>> byYear;

  /// Сокращённые на 1 ч рабочие дни (производственный календарь).
  final Map<int, Set<(int, int)>> shortenedByYear;

  final String? updated;

  static const HolidayTransfers empty = HolidayTransfers(byYear: {});

  /// [other] перекрывает дни этого экземпляра по годам (полная замена года).
  HolidayTransfers mergeYearsFrom(HolidayTransfers other) {
    if (other.byYear.isEmpty && other.shortenedByYear.isEmpty) return this;
    final merged = Map<int, Set<(int, int)>>.from(byYear);
    for (final e in other.byYear.entries) {
      merged[e.key] = Set<(int, int)>.from(e.value);
    }
    final mergedShortened = Map<int, Set<(int, int)>>.from(shortenedByYear);
    for (final e in other.shortenedByYear.entries) {
      mergedShortened[e.key] = Set<(int, int)>.from(e.value);
    }
    return HolidayTransfers(
      byYear: merged,
      shortenedByYear: mergedShortened,
      updated: other.updated ?? updated,
    );
  }

  static Set<(int, int)> _parseDayPairs(Object? list) {
    final days = <(int, int)>{};
    if (list is! List) return days;
    for (final item in list) {
      if (item is List && item.length >= 2) {
        final m = int.tryParse(item[0].toString());
        final d = int.tryParse(item[1].toString());
        if (m != null && d != null) days.add((m, d));
      }
    }
    return days;
  }

  static Map<int, Set<(int, int)>> _parseYearsMap(Object? yearsRaw) {
    final byYear = <int, Set<(int, int)>>{};
    if (yearsRaw is! Map) return byYear;
    for (final e in yearsRaw.entries) {
      final year = int.tryParse(e.key.toString());
      if (year == null) continue;
      final days = _parseDayPairs(e.value);
      if (days.isNotEmpty) byYear[year] = days;
    }
    return byYear;
  }

  /// Как [_parseYearsMap], но пустой список года сохраняется (чтобы сбросить).
  static Map<int, Set<(int, int)>> _parseShortenedMap(Object? yearsRaw) {
    final byYear = <int, Set<(int, int)>>{};
    if (yearsRaw is! Map) return byYear;
    for (final e in yearsRaw.entries) {
      final year = int.tryParse(e.key.toString());
      if (year == null) continue;
      byYear[year] = _parseDayPairs(e.value);
    }
    return byYear;
  }

  factory HolidayTransfers.fromJson(Map<String, dynamic> json) {
    return HolidayTransfers(
      byYear: _parseYearsMap(json['years']),
      shortenedByYear: _parseShortenedMap(json['shortened']),
      updated: json['updated']?.toString(),
    );
  }

  factory HolidayTransfers.fromJsonString(String raw) {
    final decoded = jsonDecode(raw);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('holiday transfers: expected object');
    }
    return HolidayTransfers.fromJson(decoded);
  }

  Map<String, dynamic> toJson() => {
        if (updated != null) 'updated': updated,
        'years': {
          for (final e in byYear.entries)
            '${e.key}': [
              for (final d in e.value) [d.$1, d.$2],
            ],
        },
        'shortened': {
          for (final e in shortenedByYear.entries)
            '${e.key}': [
              for (final d in e.value) [d.$1, d.$2],
            ],
        },
      };
}
