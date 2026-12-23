import 'batch_plan.dart';
import 'meal_plan.dart';

/// How a week copy treats the dishes already planned in the target week.
enum WeekCopyMode {
  /// Only completely free slots (a day and a meal with no entry at all) get dishes.
  fillEmpty,

  /// Every entry of the target week is removed and replaced by the copied dishes.
  replace,
}

/// One dish of a week, described by its weekday instead of a date, so it can
/// be put into any week.
class WeekDish {
  const WeekDish({
    required this.weekday,
    required this.meal,
    required this.recipeId,
    required this.portions,
    this.group,
  });

  /// 1 = Monday ... 7 = Sunday.
  final int weekday;
  final MealType meal;
  final String recipeId;
  final int portions;

  /// Dishes with the same group and recipe were one cooking (a batch).
  final String? group;

  @override
  bool operator ==(Object other) =>
      other is WeekDish &&
      other.weekday == weekday &&
      other.meal == meal &&
      other.recipeId == recipeId &&
      other.portions == portions &&
      other.group == group;

  @override
  int get hashCode => Object.hash(weekday, meal, recipeId, portions, group);

  @override
  String toString() => 'WeekDish($weekday, ${meal.name}, $recipeId, $portions, $group)';
}

/// What a week operation adds and removes. Undo reverses exactly this.
class WeekChange {
  const WeekChange({this.added = const [], this.removed = const [], this.onlyPastDays = false});

  final List<PlanEntry> added;
  final List<PlanEntry> removed;

  /// True when dishes were offered but all of them are dated before the
  /// `notBefore` day, so nothing could be put: the past is never changed.
  final bool onlyPastDays;

  bool get isEmpty => added.isEmpty && removed.isEmpty;
}

/// The shared plan may not be changed by this person.
class PlanReadOnlyException implements Exception {
  const PlanReadOnlyException();

  @override
  String toString() => 'PlanReadOnlyException';
}

/// The dishes of the Monday to Sunday week that contains [day]. A dish's
/// group is its batch id.
List<WeekDish> weekDishesOf(MealPlan plan, DateTime day) => [
      for (final e in plan.entriesIn(DateRange.week(day)))
        WeekDish(
          weekday: e.date.weekday,
          meal: e.meal,
          recipeId: e.recipeId,
          portions: e.portions,
          group: e.batchId,
        ),
    ];

/// Puts [dishes] into the week that contains [targetDay].
///
/// Dish date = Monday of the target week + (weekday - 1) days. Entries outside
/// the target week are never changed.
///
/// Batches: the dishes that are really put are grouped by (group, recipe). A
/// group of 2 or more gets one new shared batch id, built from the earliest
/// dish; if that id is already used by the plan, '-2', '-3', ... is appended.
/// A group with a single dish put becomes a plain dish (no batch id). A batch
/// cut by the week border or by occupied slots keeps only the copied part
/// linked; its first day becomes the cooking day.
WeekChange placeDishes(
  MealPlan plan,
  DateTime targetDay,
  List<WeekDish> dishes,
  WeekCopyMode mode, {
  DateTime? notBefore,
}) {
  if (dishes.isEmpty) return const WeekChange();
  final target = DateRange.week(targetDay);
  final planned = plan.entriesIn(target);

  DateTime dateOf(WeekDish dish) => DateTime.utc(
        target.start.year,
        target.start.month,
        target.start.day + dish.weekday - 1,
      );

  // Dishes dated before [notBefore] are never put, and past entries are never removed.
  bool isPast(DateTime date) => notBefore != null && date.isBefore(notBefore);
  final onlyPastDays = dishes.isNotEmpty && dishes.every((d) => isPast(dateOf(d)));
  final open = [for (final d in dishes) if (!isPast(dateOf(d))) d];

  final occupied = <(DateTime, MealType)>{for (final e in planned) (e.date, e.meal)};
  final put = mode == WeekCopyMode.fillEmpty
      ? [for (final d in open) if (!occupied.contains((dateOf(d), d.meal))) d]
      : open;
  if (put.isEmpty) return WeekChange(onlyPastDays: onlyPastDays);
  final removed = mode == WeekCopyMode.replace
      ? [for (final e in planned) if (!isPast(e.date)) e]
      : const <PlanEntry>[];

  // Batch ids already used by the plan; new batches must not reuse them.
  final usedBatchIds = <String>{
    for (final e in plan.entries)
      if (e.batchId != null) e.batchId!,
  };
  final groups = <(String, String), List<WeekDish>>{};
  for (final d in put) {
    final g = d.group;
    if (g == null) continue;
    groups.putIfAbsent((g, d.recipeId), () => []).add(d);
  }
  final batchIds = <(String, String), String>{};
  for (final group in groups.entries) {
    if (group.value.length < 2) continue;
    // The earliest dish decides the cooking day; on a tie the first one wins.
    final first = group.value.reduce((a, b) => dateOf(b).isBefore(dateOf(a)) ? b : a);
    final base = newBatchId(first.recipeId, dateOf(first), first.meal);
    var id = base;
    var n = 2;
    while (usedBatchIds.contains(id)) {
      id = '$base-$n';
      n++;
    }
    usedBatchIds.add(id);
    batchIds[group.key] = id;
  }

  return WeekChange(
    added: [
      for (final d in put)
        PlanEntry(
          date: dateOf(d),
          meal: d.meal,
          recipeId: d.recipeId,
          portions: d.portions,
          batchId: d.group == null ? null : batchIds[(d.group!, d.recipeId)],
        ),
    ],
    removed: removed,
  );
}

/// Copies the week of [source] onto the week of [target]. Empty when both
/// days are in the same week.
WeekChange copyWeek(
  MealPlan plan,
  DateTime source,
  DateTime target,
  WeekCopyMode mode, {
  DateTime? notBefore,
}) {
  if (DateRange.week(source) == DateRange.week(target)) return const WeekChange();
  return placeDishes(plan, target, weekDishesOf(plan, source), mode, notBefore: notBefore);
}
