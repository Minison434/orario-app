/// One dish eaten on a day: which recipe and how many portions.
class DayDish {
  const DayDish({required this.recipeId, required this.portions});
  final String recipeId;
  final int portions;
}

/// What a day of dishes adds up to.
class DayStats {
  const DayStats({required this.dishes, required this.cookMinutes, required this.kcal});
  final int dishes;       // how many entries the day has
  final int cookMinutes;  // total cooking time
  final int kcal;         // total calories eaten
}

/// Adds up one day.
DayStats dayStats(
  List<DayDish> dishes, {
  required Map<String, int> minutes,         // cooking minutes of a recipe, by recipe id
  required Map<String, int> kcalPerServing,  // calories of one serving of a recipe, by recipe id
}) {
  final distinctRecipeIds = <String>{};
  var totalCookMinutes = 0;
  var totalKcal = 0;

  for (final dish in dishes) {
    distinctRecipeIds.add(dish.recipeId);
    final kcalValue = kcalPerServing[dish.recipeId];
    if (kcalValue != null && kcalValue > 0) {
      totalKcal += kcalValue * dish.portions;
    }
  }

  for (final recipeId in distinctRecipeIds) {
    final minutesValue = minutes[recipeId];
    if (minutesValue != null && minutesValue > 0) {
      totalCookMinutes += minutesValue;
    }
  }

  return DayStats(
    dishes: dishes.length,
    cookMinutes: totalCookMinutes,
    kcal: totalKcal,
  );
}
