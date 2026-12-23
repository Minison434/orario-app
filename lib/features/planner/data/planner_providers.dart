import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleListener;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../family_group/data/data_scope.dart';
import '../../recipes/data/seed_repository.dart';
import '../../shopping/data/pantry_provider.dart';
import '../../shopping/domain/shopping_list_builder.dart';
import '../domain/copy_day.dart';
import '../domain/copy_week.dart';
import '../domain/meal_plan.dart';
import '../domain/period_summary.dart';
import '../domain/plan_store.dart';
import '../domain/shareable_recipe.dart';
import 'local_plan_store.dart';

/// The wall clock. Overridden in tests.
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// Today as a date. Recomputed at midnight and when the app is resumed.
///
/// The midnight timer is armed only while the provider has listeners: it is
/// cancelled on `onCancel` and re-armed on `onResume`, so no timer is left
/// pending after the widget tree is gone.
final todayProvider = Provider<DateTime>((ref) {
  final clock = ref.watch(clockProvider);
  final today = dateOnly(clock());
  Timer? timer;
  // The timer runs only while somebody listens. It fires at once when the day
  // has already changed, otherwise a second past the next midnight. The provider
  // is invalidated from the timer, never from inside a life-cycle callback.
  void arm() {
    timer?.cancel();
    final now = clock();
    final wait = dateOnly(now) != today
        ? Duration.zero
        : DateTime(now.year, now.month, now.day + 1, 0, 0, 1).difference(now);
    timer = Timer(wait, ref.invalidateSelf);
  }

  arm();
  ref.onCancel(() => timer?.cancel());
  ref.onResume(arm);
  ref.onDispose(() => timer?.cancel());
  try {
    final listener = AppLifecycleListener(onResume: arm);
    ref.onDispose(listener.dispose);
  } catch (_) {
    // No widgets binding (plain unit tests): there is no lifecycle to follow.
  }
  return today;
});

/// What the planner shows: a period and a date inside it.
class PlannerView {
  const PlannerView({required this.period, required this.anchor});

  final PlanPeriod period;
  final DateTime anchor;

  DateRange get range => DateRange.forPeriod(period, anchor);
}

class PlannerViewNotifier extends Notifier<PlannerView> {
  @override
  PlannerView build() {
    // Keep following today; a date the user moved to stays.
    ref.listen(todayProvider, (previous, next) {
      if (state.anchor == previous) state = PlannerView(period: state.period, anchor: next);
    });
    return PlannerView(period: PlanPeriod.week, anchor: ref.read(todayProvider));
  }

  void setPeriod(PlanPeriod period) =>
      state = PlannerView(period: period, anchor: state.anchor);

  /// Moves one day, week or month back (-1) or forward (+1).
  void shift(int direction) {
    final a = state.anchor;
    final next = switch (state.period) {
      PlanPeriod.day => DateTime.utc(a.year, a.month, a.day + direction),
      PlanPeriod.week => DateTime.utc(a.year, a.month, a.day + 7 * direction),
      PlanPeriod.month => DateTime.utc(a.year, a.month + direction, 1),
    };
    state = PlannerView(period: state.period, anchor: next);
  }

  void goToDay(DateTime day) =>
      state = PlannerView(period: PlanPeriod.day, anchor: dateOnly(day));

  void goToToday() =>
      state = PlannerView(period: state.period, anchor: ref.read(todayProvider));
}

final plannerViewProvider =
    NotifierProvider<PlannerViewNotifier, PlannerView>(PlannerViewNotifier.new);

/// Where the plan is stored: on this device, or shared in the family group.
final planStoreProvider = Provider<PlanStore>((ref) => switch (ref.watch(dataScopeProvider)) {
      PersonalScope() => const LocalPlanStore(),
      GroupScope(:final groupId) => ref.watch(groupDataFactoryProvider)!.plan(groupId),
      WaitingScope() => const BlockedPlanStore(),
      FailedScope(:final error) => BlockedPlanStore(error),
    });

/// The user's plan: held in memory, kept durable by the [PlanStore].
class MealPlanNotifier extends AsyncNotifier<MealPlan> {
  @override
  Future<MealPlan> build() {
    final first = Completer<MealPlan>();
    final sub = ref.watch(planStoreProvider).watch().listen(
      (entries) {
        final plan = MealPlan(entries);
        if (!first.isCompleted) {
          first.complete(plan);
        } else {
          state = AsyncData(plan); // a change that came from the store
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!first.isCompleted) {
          first.completeError(error, stack);
        } else {
          state = AsyncError(error, stack);
        }
      },
    );
    ref.onDispose(sub.cancel);
    return first.future;
  }

  List<PlanEntry> get _entries => [...?state.value?.entries];

  Future<void> _save(List<PlanEntry> entries) async {
    // [entries] was built from the plan in memory: before it is loaded that is an empty list,
    // and saving it would erase the stored plan.
    if (!state.hasValue) throw StateError('The plan is not loaded');
    state = AsyncData(MealPlan(entries));
    await ref.read(planStoreProvider).save(entries);
  }

  /// Own recipes cannot go into the shared plan (other people have no way to open them).
  void _checkShareable(Iterable<String> recipeIds) {
    if (ref.read(sharedPlanProvider) && !recipeIds.every(isShareableRecipeId)) {
      throw const OwnRecipeNotSharedException();
    }
  }

  Future<void> add({
    required DateTime date,
    required MealType meal,
    required String recipeId,
    int portions = 2,
  }) {
    _checkShareable([recipeId]);
    return _save([
        ..._entries,
        PlanEntry(date: date, meal: meal, recipeId: recipeId, portions: portions),
      ]);
  }

  /// Adds several entries at once (a batch cooked once, eaten on several days).
  Future<void> addAll(Iterable<PlanEntry> added) {
    _checkShareable(added.map((e) => e.recipeId));
    return _save([..._entries, ...added]);
  }

  /// Replaces one entry by others (a plain dish turned into a batch).
  Future<void> replaceEntry(PlanEntry old, Iterable<PlanEntry> replacement) {
    _checkShareable(replacement.map((e) => e.recipeId));
    return _save([..._entries.where((e) => e.id != old.id), ...replacement]);
  }

  /// Removes every planned portion of a recipe (the recipe was deleted).
  Future<void> removeRecipe(String recipeId) =>
      _save(_entries.where((e) => e.recipeId != recipeId).toList());

  Future<void> remove(PlanEntry entry) =>
      _save(_entries.where((e) => e.id != entry.id).toList());

  /// Copies the dishes of [source] to every day of [targets]. Only adds; see
  /// [entriesToCopy]. Returns the entries that were added, to undo them.
  Future<List<PlanEntry>> copyDay(DateTime source, Iterable<DateTime> targets) async {
    final plan = state.value ?? const MealPlan([]);
    final added = entriesToCopy(plan, source, targets, notBefore: ref.read(todayProvider));
    if (added.isNotEmpty) await _save([..._entries, ...added]);
    return added;
  }

  /// Removes exactly these entries (undo of a copy).
  Future<void> removeEntries(Iterable<PlanEntry> toRemove) {
    final ids = {for (final r in toRemove) r.id};
    return _save(_entries.where((e) => !ids.contains(e.id)).toList());
  }

  /// Applies a week copy or template change in one save: removes
  /// [WeekChange.removed] and adds [WeekChange.added].
  Future<void> applyWeekChange(WeekChange change) {
    if (!ref.read(canEditPlanProvider)) throw const PlanReadOnlyException();
    if (change.isEmpty) return Future.value();
    if (state.value == null) throw StateError('The plan is not loaded');
    _checkShareable(change.added.map((e) => e.recipeId));
    final removedIds = {for (final r in change.removed) r.id};
    return _save([
      ..._entries.where((e) => !removedIds.contains(e.id)),
      ...change.added,
    ]);
  }

  /// Reverses [applyWeekChange]: removes the added entries and puts back the
  /// removed ones (with their ids) that are not in the plan now. One save.
  Future<void> undoWeekChange(WeekChange change) {
    if (!ref.read(canEditPlanProvider)) throw const PlanReadOnlyException();
    if (state.value == null) throw StateError('The plan is not loaded');
    final current = _entries;
    final addedIds = {for (final a in change.added) a.id};
    final presentIds = {for (final e in current) e.id};
    return _save([
      ...current.where((e) => !addedIds.contains(e.id)),
      for (final r in change.removed)
        if (!presentIds.contains(r.id)) r,
    ]);
  }

  /// Sets the portions of the plain dishes of one day (not of batches, which
  /// are spread over days) from [portionsFor], for example after the family
  /// changed. It is asked once per entry, so each dish can get its own number.
  Future<void> adjustDayPortions(DateTime day, int Function(PlanEntry) portionsFor) {
    final d = dateOnly(day);
    return _save([
      for (final e in _entries)
        if (e.date == d && e.batchId == null)
          e.copyWith(portions: portionsFor(e).clamp(1, 99))
        else
          e,
    ]);
  }

  Future<void> setPortions(PlanEntry entry, int portions) {
    if (portions < 1 || portions > 99) return Future.value();
    return _save([
      for (final e in _entries)
        e.id == entry.id ? e.copyWith(portions: portions) : e,
    ]);
  }
}

final mealPlanProvider =
    AsyncNotifierProvider<MealPlanNotifier, MealPlan>(MealPlanNotifier.new);

final shoppingBuilderProvider = Provider<ShoppingListBuilder?>((ref) {
  final data = ref.watch(seedDataProvider).value;
  final pantry = ref.watch(pantryIdsProvider);
  if (data == null) return null;
  return ShoppingListBuilder(
    priceBook: ref.watch(priceBookProvider),
    ingredients: data.ingredients,
    recipes: data.recipesById,
    pantry: pantry,
  );
});

/// Totals for any date range; null until data is loaded.
final periodSummaryForProvider =
    Provider.family<PeriodSummary?, DateRange>((ref, range) {
  final data = ref.watch(seedDataProvider).value;
  final plan = ref.watch(mealPlanProvider).value;
  final calc = ref.watch(costCalculatorProvider);
  final builder = ref.watch(shoppingBuilderProvider);
  if (data == null || plan == null || calc == null || builder == null) {
    return null;
  }
  return summarizePeriod(
    plan: plan,
    range: range,
    recipes: data.recipesById,
    calculator: calc,
    shoppingBuilder: builder,
    cityId: ref.watch(selectedCityProvider).id,
  );
});

/// Totals for the period shown in the planner.
final periodSummaryProvider = Provider<PeriodSummary?>(
  (ref) => ref.watch(periodSummaryForProvider(ref.watch(plannerViewProvider).range)),
);
