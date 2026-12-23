import '../../recipes/domain/recipe.dart';
import '../domain/auto_plan_rules.dart';
import '../domain/meal_plan.dart';

/// The dish that takes the place of [current] at [meal] in the auto plan, or null
/// when nothing else fits.
///
/// [pool] is already filtered by allergens, equipment and shareability. The
/// candidates follow the rules of the auto plan (auto_plan_rules.dart): a second
/// dish (a side, or a salad without protein) at lunch or dinner gives way to another
/// second dish; any other dish gets the dishes that people would cook for [meal] on
/// the day of [date] (weekend when it is a Saturday or Sunday; a weekday when [date]
/// is null). They are walked in the order of their ids, cyclically, starting after
/// [current]. The first one that is not in [avoidIds] and passes [fitsBudget] wins;
/// if there is none, [avoidIds] is ignored. A dish of [forbiddenIds] (already at the
/// same day and meal) is never offered.
Recipe? nextSwapDish({
  required Recipe current,
  required MealType meal,
  required List<Recipe> pool,
  required bool Function(Recipe) hasProtein,
  required Set<String> avoidIds,
  Set<String> forbiddenIds = const {},
  required bool Function(Recipe) fitsBudget,
  DateTime? date,
}) {
  final weekend = date != null && isWeekend(date);
  final mainMeal = meal == MealType.lunch || meal == MealType.dinner;

  final List<Recipe> candidates;
  if (mainMeal && isSecondDish(current, hasProtein)) {
    candidates = autoPlanSideDishes(meal, pool, weekend: weekend, hasProtein: hasProtein);
  } else {
    candidates = autoPlanDishes(meal, pool, weekend: weekend, hasProtein: hasProtein);
  }
  candidates.sort((a, b) => a.id.compareTo(b.id));

  final after = candidates.indexWhere((r) => r.id.compareTo(current.id) > 0);
  final start = after < 0 ? 0 : after;
  final ordered = [...candidates.skip(start), ...candidates.take(start)];
  for (final avoid in [avoidIds, const <String>{}]) {
    for (final r in ordered) {
      if (r.id == current.id || forbiddenIds.contains(r.id)) continue;
      if (!avoid.contains(r.id) && fitsBudget(r)) return r;
    }
  }
  return null;
}
