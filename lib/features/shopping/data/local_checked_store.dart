import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../domain/checked_store.dart';

const _checkedKey = 'shopping_checked_v1';

/// Marks of periods that ended more than this many days ago are dropped.
const checkedKeepDays = 60;

/// Mark key format: 'YYYYMMDD-YYYYMMDD|...' (period start, period end, item).
final _markPeriod = RegExp(r'^(\d{4})(\d{2})(\d{2})-(\d{4})(\d{2})(\d{2})\|');

/// The personal marks, saved on the device (shared_preferences).
class LocalCheckedStore implements CheckedStore {
  const LocalCheckedStore({this.clock});

  final DateTime Function()? clock;

  DateTime _now() => (clock ?? DateTime.now)();

  /// One event: the saved marks. Nothing else changes them from outside.
  @override
  Stream<Set<String>> watch() => Stream.fromFuture(_load());

  Future<Set<String>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    return (prefs.getStringList(_checkedKey) ?? const <String>[]).toSet();
  }

  /// True when the mark's period ended strictly before [cutoff]. Keys that do
  /// not match the format are never dropped.
  static bool _endsBefore(String key, DateTime cutoff) {
    final m = _markPeriod.firstMatch(key);
    if (m == null) return false;
    final end = DateTime.utc(int.parse(m[4]!), int.parse(m[5]!), int.parse(m[6]!));
    return end.isBefore(cutoff);
  }

  @override
  Future<void> setChecked(String key, bool checked) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _now().toUtc();
    final cutoff = DateTime.utc(today.year, today.month, today.day)
        .subtract(const Duration(days: checkedKeepDays));
    final keys = (prefs.getStringList(_checkedKey) ?? const <String>[])
        .where((k) => !_endsBefore(k, cutoff))
        .toSet();
    if (checked) {
      keys.add(key);
    } else {
      keys.remove(key);
    }
    await checkWrite(_checkedKey, prefs.setStringList(_checkedKey, keys.toList()));
  }
}
