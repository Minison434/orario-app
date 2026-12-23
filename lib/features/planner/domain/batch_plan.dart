import '../../recipes/domain/recipe.dart';
import 'meal_plan.dart';

/// Portions eaten on one day of a batch.
class BatchDay {
  const BatchDay(this.date, this.portions);

  final DateTime date;
  final int portions;
}

/// Splits [portions] over [days] consecutive days from [start]. Earlier days
/// get the extra portion when it does not divide evenly: fresh food is eaten
/// first. Each day gets at least one portion, so [days] never exceeds
/// [portions].
List<BatchDay> distributeBatch({
  required DateTime start,
  required int days,
  required int portions,
}) {
  assert(days >= 1 && portions >= 1);
  final n = days > portions ? portions : days;
  final base = portions ~/ n;
  final extra = portions % n;
  final first = dateOnly(start);
  return [
    for (var i = 0; i < n; i++)
      BatchDay(DateTime.utc(first.year, first.month, first.day + i), base + (i < extra ? 1 : 0)),
  ];
}

/// How many days a dish may be spread over: the fridge time of the dish.
int maxBatchDays(Recipe recipe) => recipe.storage?.fridgeDays ?? 1;

/// An id shared by the entries of one cooking.
String newBatchId(String recipeId, DateTime start, MealType meal) {
  final d = dateOnly(start);
  return '$recipeId@${d.year}-${d.month}-${d.day}-${meal.name}';
}

/// Cooking facts of one batch: when it is cooked and how much.
class BatchCooking {
  const BatchCooking({
    required this.cookDate,
    required this.totalPortions,
    required this.days,
    required this.isCookDay,
  });

  /// The earliest day of the batch in the whole plan.
  final DateTime cookDate;

  /// Portions of all entries of the batch.
  final int totalPortions;

  /// Distinct dates the batch is eaten on.
  final int days;

  /// True for an entry on [cookDate].
  final bool isCookDay;
}

/// Cook date, dates and portions of one batch.
class _BatchAgg {
  _BatchAgg(this.cook);

  DateTime cook;
  final Set<DateTime> dates = {};
  int portions = 0;

  void add(PlanEntry e) {
    if (e.date.isBefore(cook)) cook = e.date;
    dates.add(e.date);
    portions += e.portions;
  }
}

/// All batches of the plan by batch id, in one pass.
Map<String, _BatchAgg> _batches(MealPlan plan) {
  final map = <String, _BatchAgg>{};
  for (final e in plan.entries) {
    final id = e.batchId;
    if (id == null) continue;
    map.putIfAbsent(id, () => _BatchAgg(e.date)).add(e);
  }
  return map;
}

/// Cooking facts of the batch [entry] belongs to, over the whole plan; null
/// for a dish without a batchId. Does not need the recipe.
BatchCooking? cookingOf(MealPlan plan, PlanEntry entry) {
  final id = entry.batchId;
  if (id == null) return null;
  final agg = _batches(plan)[id];
  if (agg == null) return null;
  return BatchCooking(
    cookDate: agg.cook,
    totalPortions: agg.portions,
    days: agg.dates.length,
    isCookDay: entry.date == agg.cook,
  );
}

/// Entries whose food is bought within [range]: a batch is bought whole on
/// its cooking day. A plain entry counts by its own date. Entries are
/// returned unchanged, with their own dates and portions, ordered by date
/// then meal type.
List<PlanEntry> entriesBoughtIn(MealPlan plan, DateRange range) {
  final batches = _batches(plan);
  final result = plan.entries.where((e) {
    final id = e.batchId;
    final boughtOn = id == null ? e.date : batches[id]!.cook;
    return range.contains(boughtOn);
  }).toList()
    ..sort((a, b) {
      final byDate = a.date.compareTo(b.date);
      return byDate != 0 ? byDate : a.meal.index.compareTo(b.meal.index);
    });
  return result;
}

/// What a planned portion of a batch looks like to the person.
class BatchInfo {
  const BatchInfo({
    required this.cookDate,
    required this.lastGoodDate,
    required this.totalPortions,
    required this.isCookDay,
    required this.daysLeft,
    required this.days,
  });

  /// The first day of the batch: the day it is cooked.
  final DateTime cookDate;

  /// The last day the dish is still good in the fridge.
  final DateTime lastGoodDate;
  final int totalPortions;
  final bool isCookDay;

  /// Distinct days the batch is eaten on.
  final int days;

  /// Days after this entry's day until the dish is no longer good; negative
  /// when the entry is planned after that.
  final int daysLeft;

  bool get expired => daysLeft < 0;
}

/// Facts about the batch [entry] belongs to; null for a dish without a batch
/// or without a storage time.
BatchInfo? batchInfoOf(MealPlan plan, PlanEntry entry, Recipe recipe) {
  final storage = recipe.storage;
  if (storage == null) return null;
  final cooking = cookingOf(plan, entry);
  if (cooking == null) return null;
  final cook = cooking.cookDate;
  final last = DateTime.utc(cook.year, cook.month, cook.day + storage.fridgeDays - 1);
  return BatchInfo(
    cookDate: cook,
    lastGoodDate: last,
    totalPortions: cooking.totalPortions,
    isCookDay: cooking.isCookDay,
    daysLeft: last.difference(entry.date).inDays,
    days: cooking.days,
  );
}
