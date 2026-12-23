import 'package:shared_preferences/shared_preferences.dart';

/// Suffix of the slots where a damaged value is kept: `<key>_corrupt`, `<key>_corrupt_2`..`<key>_corrupt_5`.
const corruptSuffix = '_corrupt';

const _maxCorruptSlots = 5;

/// A preference could not be written; nothing was saved.
class StorageWriteException implements Exception {
  const StorageWriteException(this.key);

  final String key;

  @override
  String toString() => 'StorageWriteException($key)';
}

/// All slot keys where a damaged value of [key] may be kept.
List<String> corruptSlotKeys(String key) => [
      '$key$corruptSuffix',
      for (var i = 2; i <= _maxCorruptSlots; i++) '$key${corruptSuffix}_$i',
    ];

/// Copies the stored raw value of [key] into a corrupt slot when [intact] says
/// it is not fully readable. The same raw is never copied twice.
Future<void> keepDamaged(
  SharedPreferences prefs,
  String key,
  bool Function(String raw) intact,
) async {
  final raw = prefs.get(key);
  if (raw is! String || raw.isEmpty) return;
  var ok = false;
  try {
    ok = intact(raw);
  } catch (_) {
    ok = false;
  }
  if (ok) return;

  final slots = corruptSlotKeys(key);
  for (final slot in slots) {
    if (prefs.get(slot) == raw) return;
  }
  var target = slots.last;
  for (final slot in slots) {
    if (prefs.get(slot) == null) {
      target = slot;
      break;
    }
  }
  final saved = await prefs.setString(target, raw);
  if (!saved) throw StorageWriteException(key);
}

/// Reads a String preference; keeps a damaged value first. Errors while
/// keeping are swallowed so the app keeps working.
Future<String?> readSafe(
  SharedPreferences prefs,
  String key,
  bool Function(String raw) intact,
) async {
  try {
    await keepDamaged(prefs, key, intact);
  } catch (_) {
    // The app must live even when the copy fails.
  }
  final raw = prefs.get(key);
  return raw is String ? raw : null;
}

/// Writes a String preference (null removes it). With [intact] the damaged
/// old value is kept first; if that fails nothing is written.
Future<void> writeSafe(
  SharedPreferences prefs,
  String key,
  String? value, {
  bool Function(String)? intact,
}) async {
  if (intact != null) await keepDamaged(prefs, key, intact);
  if (value == null) {
    await checkWrite(key, prefs.remove(key));
    return;
  }
  await checkWrite(key, prefs.setString(key, value));
}

/// Throws [StorageWriteException] when the write [op] reported false.
Future<void> checkWrite(String key, Future<bool> op) async {
  if (!await op) throw StorageWriteException(key);
}
