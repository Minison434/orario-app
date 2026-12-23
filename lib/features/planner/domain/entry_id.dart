import 'dart:math';

/// Stable identity of a plan entry. It is the document id in a shared group
/// plan, so it must be plain letters, digits and dashes (no slashes).
final RegExp _validId = RegExp(r'^[A-Za-z0-9-]{1,40}$');

bool isValidEntryId(String? id) => id != null && _validId.hasMatch(id);

final Random _random = Random.secure();
const _alphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';

/// A new random id (20 characters, secure random).
String newEntryId() =>
    List.generate(20, (_) => _alphabet[_random.nextInt(_alphabet.length)]).join();

/// Id for an entry saved by an older version of the app that had no ids.
/// It depends only on the entry's content and its place among identical
/// entries, so the same stored plan always gives the same ids (FNV-1a hash).
String legacyEntryId(String content, int occurrence) {
  var h = 0x811c9dc5;
  for (final unit in '$content#$occurrence'.codeUnits) {
    h = ((h ^ unit) * 0x01000193) & 0xffffffff;
  }
  return 'old-${h.toRadixString(36)}';
}
