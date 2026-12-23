import '../../recipes/domain/recipe.dart';
import 'meal_plan.dart';
import 'meal_suitability.dart';

/// Whether [date] is a Saturday or a Sunday.
bool isWeekend(DateTime date) => date.weekday == DateTime.saturday || date.weekday == DateTime.sunday;

/// A plan needs at least this many dishes to pick from; below that the rules relax.
const _minDishes = 5;

/// Breakfast and snack dishes take at most this many minutes.
const _quickMinutes = 30;

/// A lunch or dinner on a weekday takes at most this many minutes.
const _weekdayMainMinutes = 60;

/// Products that make the bulk of a dish.
const autoPlanStarchProducts = ['potato', 'rice', 'buckwheat', 'pasta', 'millet', 'pearl_barley'];

/// How often a week may repeat: one dish at most [maxPerDish] times, one of the
/// [autoPlanStarchProducts] in at most [maxPerStarch] dishes.
class AutoPlanLimits {
  const AutoPlanLimits._(this.maxPerDish, this.maxPerStarch);

  /// What every plan tries first.
  static const strict = AutoPlanLimits._(2, 5);

  /// Only for a plan that does not fit the budget under [strict].
  static const soft = AutoPlanLimits._(3, 8);

  final int maxPerDish;
  final int maxPerStarch;
}

bool _isMainMeal(MealType meal) => meal == MealType.lunch || meal == MealType.dinner;

/// Time limit for [meal]; null means no limit.
int? _timeLimit(MealType meal, bool weekend) {
  if (meal == MealType.breakfast || meal == MealType.snack) return _quickMinutes;
  return weekend ? null : _weekdayMainMinutes;
}

/// Category rule of [meal] (strict): a breakfast is a breakfast dish, a snack is not a prep dish,
/// the other meals use [suitsMeal].
bool _strictFits(MealType meal, Recipe recipe) {
  switch (meal) {
    case MealType.breakfast:
      if (recipe.meals.isNotEmpty) return recipe.meals.contains(meal);
      return recipe.categories.contains(RecipeCategory.breakfast);
    case MealType.snack:
      return suitsMeal(meal, recipe) &&
          (recipe.meals.isNotEmpty || !recipe.categories.contains(RecipeCategory.prep));
    case MealType.lunch:
    case MealType.dinner:
      return suitsMeal(meal, recipe);
  }
}

/// Dishes for [meal] under the strict category rule and an optional time limit. A lunch or
/// dinner is a real dish: no sides or desserts, with protein when there is any, else mains,
/// else whatever fits.
List<Recipe> _mealDishes(
  MealType meal,
  List<Recipe> pool, {
  required int? maxMinutes,
  required bool Function(Recipe) hasProtein,
}) {
  final suitable = [
    for (final r in pool)
      if (_strictFits(meal, r) && (maxMinutes == null || r.minutes <= maxMinutes)) r,
  ];
  if (!_isMainMeal(meal)) return suitable;
  final mains = suitable
      .where((r) => !r.categories.contains(RecipeCategory.sides) && !r.categories.contains(RecipeCategory.desserts))
      .toList();
  final withProtein = mains.where(hasProtein).toList();
  if (withProtein.isNotEmpty) return withProtein;
  return mains.isNotEmpty ? mains : suitable;
}

/// The first list with at least five dishes; if none has five, the last one that is not empty.
List<Recipe> _firstEnough(List<List<Recipe>> steps) {
  var last = <Recipe>[];
  for (final step in steps) {
    if (step.length >= _minDishes) return step;
    if (step.isNotEmpty) last = step;
  }
  return last;
}

/// Dishes that people would cook for [meal] from [pool]. Strict category and time first; the
/// rules relax one step at a time while there are fewer than five dishes: (1) category and time,
/// (2) category without time, (3) [suitsMeal] without time. A lunch or dinner has no third step:
/// it would let in sides, desserts and dishes without protein.
List<Recipe> autoPlanDishes(
  MealType meal,
  List<Recipe> pool, {
  required bool weekend,
  required bool Function(Recipe) hasProtein,
}) =>
    _firstEnough([
      _mealDishes(meal, pool, maxMinutes: _timeLimit(meal, weekend), hasProtein: hasProtein),
      _mealDishes(meal, pool, maxMinutes: null, hasProtein: hasProtein),
      if (!_isMainMeal(meal)) [for (final r in pool) if (suitsMeal(meal, r)) r],
    ]);

/// Whether [recipe] is a second dish: a side dish, or a salad without protein.
bool isSecondDish(Recipe recipe, bool Function(Recipe) hasProtein) =>
    recipe.categories.contains(RecipeCategory.sides) ||
    (recipe.categories.contains(RecipeCategory.salads) && !hasProtein(recipe));

/// Second dishes that may go with a lunch or dinner from [pool]: the same time rule as
/// [autoPlanDishes], with the same fallback when there are fewer than five. Other meals get none.
List<Recipe> autoPlanSideDishes(
  MealType meal,
  List<Recipe> pool, {
  required bool weekend,
  required bool Function(Recipe) hasProtein,
}) {
  if (!_isMainMeal(meal)) return <Recipe>[];
  bool isSecond(Recipe r) => suitsMeal(meal, r) && isSecondDish(r, hasProtein);
  final limit = _timeLimit(meal, weekend);
  return _firstEnough([
    [for (final r in pool) if (isSecond(r) && (limit == null || r.minutes <= limit)) r],
    [for (final r in pool) if (isSecond(r)) r],
  ]);
}
