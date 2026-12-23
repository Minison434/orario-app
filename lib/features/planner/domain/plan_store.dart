import 'meal_plan.dart';

/// Where the plan lives: on this device, or shared in a family group.
/// The notifier keeps the whole list in memory; the store keeps it durable.
abstract class PlanStore {
  /// The plan now, then again whenever it changes somewhere else (another
  /// person of the group). A store may also repeat this device's own saves.
  Stream<List<PlanEntry>> watch();

  /// Makes the stored plan equal to [entries] (adds, changes, removes).
  Future<void> save(List<PlanEntry> entries);
}
