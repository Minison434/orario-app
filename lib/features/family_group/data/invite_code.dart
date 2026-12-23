/// The code that is shared with an invited person. Firestore finds an
/// invitation by its path, so the code carries both ids: `groupId.inviteId`.
String makeInviteCode(String groupId, String inviteId) => '$groupId.$inviteId';

final RegExp _idPattern = RegExp(r'^[A-Za-z0-9]{1,64}$');

/// Splits a typed code. Returns null for anything that is not two plain ids
/// (user input must never reach a document path unchecked).
({String groupId, String inviteId})? parseInviteCode(String code) {
  final parts = code.trim().split('.');
  if (parts.length != 2) return null;
  if (!_idPattern.hasMatch(parts[0]) || !_idPattern.hasMatch(parts[1])) return null;
  return (groupId: parts[0], inviteId: parts[1]);
}
