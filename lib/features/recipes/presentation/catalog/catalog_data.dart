import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/money/money.dart';
import '../../../nutrition/data/nutrition_providers.dart';
import '../../../nutrition/domain/nutrition_calculator.dart';
import '../../../own_recipes/data/own_recipes_providers.dart';
import '../../../own_recipes/domain/own_recipe.dart';
import '../../../planner/domain/cost_calculator.dart';
import '../../data/seed_repository.dart';
import '../../domain/recipe.dart';
import '../../domain/recipe_search.dart';

/// Protein per serving from which a dish counts as high in protein.
const highProteinGrams = 25;

/// The search index; rebuilt only when the data changes. Null while loading.
final recipeIndexProvider = Provider<RecipeSearchIndex?>((ref) {
  final data = ref.watch(seedDataProvider).value;
  return data == null ? null : RecipeSearchIndex(data.recipes, data.ingredients);
});

/// Own recipes by recipe id.
final ownByIdProvider = Provider<Map<String, OwnRecipe>>(
  (ref) => {for (final r in ref.watch(ownRecipesProvider).value ?? const <OwnRecipe>[]) r.id: r},
);

/// Price and nutrition of recipes, counted on first use and then remembered.
class CatalogNumbers {
  CatalogNumbers({this.calculator, required this.cityId, this.nutritionCalculator});

  final CostCalculator? calculator;
  final String cityId;
  final NutritionCalculator? nutritionCalculator;

  final _costs = <String, DishCost?>{};
  final _nutrition = <String, RecipeNutrition?>{};

  /// How many recipes have been priced.
  int get pricedCount => _costs.length;

  /// Cost of the recipe for its own number of portions; null while loading.
  DishCost? cost(Recipe r) => _costs.putIfAbsent(
        r.id,
        () => calculator?.dishCost(r, portions: r.servings, cityId: cityId),
      );

  /// Price per serving, only when every ingredient has a price.
  Money? servingPrice(Recipe r) {
    final c = cost(r);
    return c != null && c.isComplete ? c.perServing : null;
  }

  RecipeNutrition? nutrition(Recipe r) => _nutrition.putIfAbsent(
        r.id,
        () => nutritionCalculator?.recipe(r, portions: r.servings),
      );

  bool highProtein(Recipe r) =>
      (nutrition(r)?.perServingMacros?.protein ?? 0) >= highProteinGrams;
}

final catalogNumbersProvider = Provider<CatalogNumbers>(
  (ref) => CatalogNumbers(
    calculator: ref.watch(costCalculatorProvider),
    cityId: ref.watch(selectedCityProvider).id,
    nutritionCalculator: ref.watch(nutritionCalculatorProvider),
  ),
);
