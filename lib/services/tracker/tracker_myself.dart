/// Ответ `GET /v3/myself`.
class TrackerMyself {
  const TrackerMyself({
    required this.id,
    required this.display,
    this.login,
    this.uid,
    this.email,
    this.passportUid,
    this.cloudUid,
  });

  factory TrackerMyself.fromJson(Map<String, dynamic> json) {
    final login = json['login']?.toString();
    final uid = json['uid']?.toString() ??
        json['trackerUid']?.toString() ??
        json['id']?.toString();
    return TrackerMyself(
      // Для worklog createdBy предпочтителен login.
      id: (login ?? uid ?? '').trim(),
      login: login,
      uid: uid,
      display: '${json['display'] ?? login ?? uid ?? ''}',
      email: json['email'] as String?,
      passportUid: json['passportUid']?.toString(),
      cloudUid: json['cloudUid']?.toString(),
    );
  }

  /// Предпочтительный id для worklog (`login` или `uid`).
  final String id;
  final String display;
  final String? login;
  final String? uid;
  final String? email;
  final String? passportUid;
  final String? cloudUid;
}
