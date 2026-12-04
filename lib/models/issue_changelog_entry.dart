import 'issue_ref.dart';
import 'user_ref.dart';

/// Событие истории изменений задачи (`GET …/issues/{id}/changelog`).
class IssueChangelogEntry {
  const IssueChangelogEntry({
    required this.id,
    required this.updatedAt,
    required this.type,
    this.self,
    this.issue,
    this.updatedBy,
    this.fieldIds = const [],
  });

  factory IssueChangelogEntry.fromJson(Map<String, dynamic> json) {
    final issueJson = json['issue'];
    return IssueChangelogEntry(
      id: '${json['id'] ?? ''}',
      self: json['self'] as String?,
      issue: issueJson is Map<String, dynamic>
          ? IssueRef.fromJson(issueJson)
          : null,
      updatedAt: _parseDate(json['updatedAt'], field: 'updatedAt'),
      updatedBy: _userOrNull(json['updatedBy']),
      type: '${json['type'] ?? ''}',
      fieldIds: _fieldIds(json['fields']),
    );
  }

  static List<IssueChangelogEntry> listFromJson(dynamic json) {
    if (json is! List) {
      throw FormatException('Expected changelog array, got: $json');
    }
    return json
        .map((e) => IssueChangelogEntry.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  final String id;
  final String? self;
  final IssueRef? issue;
  final DateTime updatedAt;
  final UserRef? updatedBy;
  final String type;

  /// id полей из `fields[].field.id` (для фильтра шума от списаний).
  final List<String> fieldIds;

  static UserRef? _userOrNull(dynamic value) {
    if (value is Map<String, dynamic>) return UserRef.fromJson(value);
    return null;
  }

  static List<String> _fieldIds(dynamic fields) {
    if (fields is! List) return const [];
    final ids = <String>[];
    for (final item in fields) {
      if (item is! Map<String, dynamic>) continue;
      final field = item['field'];
      if (field is Map<String, dynamic>) {
        final id = field['id']?.toString().trim();
        if (id != null && id.isNotEmpty) ids.add(id);
      } else if (field is String && field.trim().isNotEmpty) {
        ids.add(field.trim());
      }
    }
    return ids;
  }

  static DateTime _parseDate(dynamic value, {required String field}) {
    if (value is! String || value.isEmpty) {
      throw FormatException('Missing $field');
    }
    final normalized = value.replaceFirstMapped(
      RegExp(r'([+-]\d{2})(\d{2})$'),
      (m) => '${m[1]}:${m[2]}',
    );
    return DateTime.parse(normalized);
  }
}
