import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../domain/meal_plan.dart';
import '../domain/plan_store.dart';
import 'plan_codec.dart';

const _planKey = 'meal_plan_v1';
const _archiveKey = 'meal_plan_archive_v1';

/// Entries older than this many days move to the archive key (still kept in the backup).
const planKeepDays = 400;

/// The personal plan, saved on the device as JSON (see [encodePlan]).
class LocalPlanStore implements PlanStore {
  const LocalPlanStore({this.clock});

  final DateTime Function()? clock;

  DateTime _now() => (clock ?? DateTime.now)();

  /// One event: the saved plan. Nothing else changes it from outside.
  @override
  Stream<List<PlanEntry>> watch() => Stream.fromFuture(_load());

  Future<List<PlanEntry>> _load() async {
    final prefs = await SharedPreferences.getInstance();
    return decodePlan(await readSafe(prefs, _planKey, isPlanIntact));
  }

  static DateTime _dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

  /// Saves the plan. Entries older than [planKeepDays] are merged into the
  /// archive key first; the main key is written without them only after that.
  @override
  Future<void> save(List<PlanEntry> entries) async {
    final prefs = await SharedPreferences.getInstance();
    final today = _now().toUtc();
    final cutoff = _dateOnly(today).subtract(const Duration(days: planKeepDays));

    final old = <PlanEntry>[];
    final fresh = <PlanEntry>[];
    for (final e in entries) {
      (_dateOnly(e.date).isBefore(cutoff) ? old : fresh).add(e);
    }
    if (old.isEmpty) {
      await writeSafe(prefs, _planKey, encodePlan(entries), intact: isPlanIntact);
      return;
    }

    try {
      final archive = decodePlan(await readSafe(prefs, _archiveKey, isPlanIntact));
      final byId = <String, PlanEntry>{for (final e in archive) e.id: e};
      for (final e in old) {
        byId[e.id] = e;
      }
      await writeSafe(prefs, _archiveKey, encodePlan(byId.values.toList()), intact: isPlanIntact);
    } catch (_) {
      // The archive is not written: keep every entry in the main key.
      await writeSafe(prefs, _planKey, encodePlan(entries), intact: isPlanIntact);
      return;
    }
    await writeSafe(prefs, _planKey, encodePlan(fresh), intact: isPlanIntact);
  }
}
