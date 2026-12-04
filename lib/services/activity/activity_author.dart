import '../../models/user_ref.dart';

/// Нормализованные идентификаторы автора (login / id / email local-part).
Set<String> authorIdentities({
  required String login,
  required String myselfId,
  Iterable<String?> extras = const [],
}) {
  final out = <String>{};
  void add(String? raw) {
    if (raw == null) return;
    final t = raw.trim().toLowerCase();
    if (t.isEmpty) return;
    out.add(t);
    final at = t.indexOf('@');
    if (at > 0) out.add(t.substring(0, at));
  }

  add(login);
  add(myselfId);
  for (final e in extras) {
    add(e);
  }
  return out;
}

bool matchesAuthor(UserRef? user, Set<String> identities) {
  if (user == null || identities.isEmpty) return false;
  final id = user.id.trim().toLowerCase();
  if (id.isEmpty) return false;
  if (identities.contains(id)) return true;
  final at = id.indexOf('@');
  if (at > 0 && identities.contains(id.substring(0, at))) return true;
  return false;
}
