import '../../../core/money/money.dart';
import '../../../core/units/quantity.dart';
import '../../planner/domain/cost_calculator.dart';
import '../../planner/domain/meal_plan.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';

/// Protein, fat and carbs in grams.
class Macros {
  const Macros({required this.protein, required this.fat, required this.carbs});

  final double protein;
  final double fat;
  final double carbs;
}

/// Energy and macros of a dish for a number of portions. Values are approximate.
class RecipeNutrition {
  const RecipeNutrition({
    required this.totalKcal,
    required this.perServingKcal,
    required this.missingIngredientIds,
    this.totalGrams,
    this.per100gKcal,
    this.totalMacros,
    this.perServingMacros,
    this.per100gMacros,
    this.missingMacroIds = const {},
    this.hasUnreadLines = false,
  });

  final int totalKcal;
  final int perServingKcal;

  /// Ingredients without energy data or without a usable unit conversion;
  /// the total is then a lower bound.
  final Set<String> missingIngredientIds;

  /// Mass of all lines in grams; null if the mass of any line is unknown or
  /// the recipe has no lines.
  final int? totalGrams;

  /// Energy per 100 g of the raw mix; null if [totalGrams] is null or 0.
  final int? per100gKcal;

  /// Macros of the whole recipe; null if no line has macro data.
  final Macros? totalMacros;

  /// [totalMacros] divided by portions; null if [totalMacros] is null.
  final Macros? perServingMacros;

  /// Macros per 100 g of the raw mix; null if [totalMacros] or [totalGrams]
  /// is null or [totalGrams] is 0.
  final Macros? per100gMacros;

  /// Lines without all three macro values or without a mass conversion.
  /// Macro totals are then a lower bound, never silently zero for these.
  final Set<String> missingMacroIds;

  /// The recipe has lines that were not read, so every total is a lower bound.
  final bool hasUnreadLines;

  bool get isComplete => missingIngredientIds.isEmpty && !hasUnreadLines;

  bool get hasCompleteMacros => missingMacroIds.isEmpty && totalMacros != null && !hasUnreadLines;
}

/// Calories of a day, a week or any range.
class PeriodNutrition {
  const PeriodNutrition({
    required this.range,
    required this.totalKcal,
    required this.kcalByDay,
    required this.hasMissingData,
  });

  final DateRange range;
  final int totalKcal;

  /// Every date of [range] is present (0 if nothing is planned).
  final Map<DateTime, int> kcalByDay;
  final bool hasMissingData;

  int get daysWithDishes => kcalByDay.values.where((k) => k > 0).length;

  /// Average per day that has planned dishes; 0 if there are none.
  int get averagePerPlannedDay =>
      daysWithDishes == 0 ? 0 : (totalKcal / daysWithDishes).round();
}

class NutritionCalculator {
  const NutritionCalculator({required this.ingredients});

  final Map<String, Ingredient> ingredients;

  /// Grams in [q] of [ingredient]: mass directly, volume through density,
  /// pieces through the piece mass. Null if the conversion is unknown.
  /// Returned in milli-grams (like [Quantity.milli]).
  int? _milliGrams(Quantity q, Ingredient ingredient) {
    switch (q.dimension) {
      case Dimension.mass:
        return q.milli;
      case Dimension.volume:
        final d = ingredient.gramsPerLiter;
        if (d == null || d <= 0) return null;
        return roundDiv(q.milli * d, 1000);
      case Dimension.count:
        final g = ingredient.gramsPerPiece;
        if (g == null || g <= 0) return null;
        // q.milli is milli-pieces; one piece weighs g grams = g*1000 mg.
        return q.milli * g;
    }
  }

  /// Energy of [q] of [ingredient] in milli-kilocalories (1000 = 1 kcal).
  int? _milliKcal(Quantity q, Ingredient ingredient) {
    final kcal100 = ingredient.kcalPer100g;
    final mg = _milliGrams(q, ingredient);
    if (kcal100 == null || mg == null) return null;
    // mg is milli-grams; kcal = grams * kcal100 / 100.
    return roundDiv(mg * kcal100, 100);
  }

  /// Macros of [mg] milli-grams of [ingredient] as (protein, fat, carbs) in
  /// milli-grams; null if the ingredient has no full macro data.
  /// Macro per 100 g is stored in tenths, so mg * (tenths) / 1000 is milli-grams.
  (int, int, int)? _macroMilliGrams(int mg, Ingredient ingredient) {
    final p = ingredient.proteinPer100g;
    final f = ingredient.fatPer100g;
    final c = ingredient.carbsPer100g;
    if (p == null || f == null || c == null) return null;
    return (
      roundDiv(mg * (p * 10).round(), 1000),
      roundDiv(mg * (f * 10).round(), 1000),
      roundDiv(mg * (c * 10).round(), 1000),
    );
  }

  RecipeNutrition recipe(Recipe recipe, {required int portions}) {
    assert(portions > 0);
    var milliKcal = 0;
    final missing = <String>{};
    var massMilli = 0;
    var massKnown = recipe.ingredients.isNotEmpty;
    var proteinMilli = 0;
    var fatMilli = 0;
    var carbsMilli = 0;
    var anyMacros = false;
    final missingMacros = <String>{};
    for (final line in recipe.ingredients) {
      final ingredient = ingredients[line.ingredientId];
      final used = scaledQuantity(line, recipe, portions);
      final kcal = ingredient == null ? null : _milliKcal(used, ingredient);
      if (kcal == null) {
        missing.add(line.ingredientId);
      } else {
        milliKcal += kcal;
      }
      final mg = ingredient == null ? null : _milliGrams(used, ingredient);
      if (ingredient == null || mg == null) {
        massKnown = false;
        missingMacros.add(line.ingredientId);
        continue;
      }
      massMilli += mg;
      final macros = _macroMilliGrams(mg, ingredient);
      if (macros == null) {
        missingMacros.add(line.ingredientId);
      } else {
        anyMacros = true;
        proteinMilli += macros.$1;
        fatMilli += macros.$2;
        carbsMilli += macros.$3;
      }
    }
    final total = roundDiv(milliKcal, 1000);
    final grams = massKnown ? roundDiv(massMilli, 1000) : null;
    final hasGrams = grams != null && grams > 0;
    final totalMacros = anyMacros
        ? Macros(protein: proteinMilli / 1000, fat: fatMilli / 1000, carbs: carbsMilli / 1000)
        : null;
    return RecipeNutrition(
      totalKcal: total,
      perServingKcal: roundDiv(milliKcal, 1000 * portions),
      missingIngredientIds: missing,
      totalGrams: grams,
      per100gKcal: hasGrams ? roundDiv(milliKcal * 100, massMilli) : null,
      totalMacros: totalMacros,
      perServingMacros: totalMacros == null
          ? null
          : Macros(
              protein: totalMacros.protein / portions,
              fat: totalMacros.fat / portions,
              carbs: totalMacros.carbs / portions,
            ),
      per100gMacros: totalMacros == null || !hasGrams
          ? null
          : Macros(
              protein: proteinMilli * 100 / massMilli,
              fat: fatMilli * 100 / massMilli,
              carbs: carbsMilli * 100 / massMilli,
            ),
      missingMacroIds: missingMacros,
      hasUnreadLines: recipe.hasUnreadLines,
    );
  }

  PeriodNutrition period({
    required MealPlan plan,
    required DateRange range,
    required Map<String, Recipe> recipes,
  }) {
    final byDay = {for (final d in range.dates) d: 0};
    var missing = false;
    for (final entry in plan.entriesIn(range)) {
      final r = recipes[entry.recipeId];
      if (r == null) continue;
      final n = recipe(r, portions: entry.portions);
      byDay[entry.date] = byDay[entry.date]! + n.totalKcal;
      if (!n.isComplete) missing = true;
    }
    return PeriodNutrition(
      range: range,
      totalKcal: byDay.values.fold(0, (a, b) => a + b),
      kcalByDay: byDay,
      hasMissingData: missing,
    );
  }
}
