import '../../../core/units/quantity.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';

/// Products that carry the protein of a meal besides meat and fish (those are
/// recognised by their store aisle).
const _proteinProducts = {
  'egg',
  'cottage_cheese',
  'cheese',
  'mozzarella',
  'brynza',
  'feta',
  'processed_cheese',
  'lentils',
  'canned_beans',
  'chickpeas',
};

/// A lunch or dinner needs at least this many grams of a protein product per
/// serving (a cutlet is ~100 g, an omelette ~130 g, borscht with meat ~75 g;
/// an egg in a batter for four is only ~14 g).
const minProteinGramsPerServing = 45;

/// Grams of protein products (meat, fish, egg, cheese, legumes) per serving.
int proteinGramsPerServing(Recipe recipe, Map<String, Ingredient> ingredients) {
  var milliGrams = 0;
  for (final line in recipe.ingredients) {
    final product = ingredients[line.ingredientId];
    if (product == null) continue;
    if (product.aisle != Aisle.meat && !_proteinProducts.contains(product.id)) continue;
    final mass = line.quantity.convertTo(
      Dimension.mass,
      gramsPerLiter: product.gramsPerLiter,
      gramsPerPiece: product.gramsPerPiece,
    );
    if (mass != null) milliGrams += mass.milli;
  }
  return milliGrams ~/ (1000 * recipe.servings);
}

/// The protein product with the largest share in the dish (its id), or null when there is none.
String? mainProteinOf(Recipe recipe, Map<String, Ingredient> ingredients) {
  String? best;
  var bestMilli = 0;
  for (final line in recipe.ingredients) {
    final product = ingredients[line.ingredientId];
    if (product == null) continue;
    if (product.aisle != Aisle.meat && !_proteinProducts.contains(product.id)) continue;
    final mass = line.quantity.convertTo(
      Dimension.mass,
      gramsPerLiter: product.gramsPerLiter,
      gramsPerPiece: product.gramsPerPiece,
    );
    if (mass != null && mass.milli > bestMilli) {
      bestMilli = mass.milli;
      best = product.id;
    }
  }
  return best;
}

/// Products that make a dish filling on their own: potatoes, grains, pasta, bread, flour.
const _carbProducts = {
  'potato', 'rice', 'buckwheat', 'pasta', 'millet', 'pearl_barley', 'semolina', 'oats', 'egg_noodles',
  'bread', 'toast_bread', 'baguette', 'burger_bun', 'lavash', 'tortilla', 'instant_noodles',
  'lasagna_sheets', 'flour', 'rice_paper', 'canned_corn', 'pumpkin',
};

/// Dishes that are a whole meal already, whatever they contain.
const _completeCategories = {
  RecipeCategory.soups,
  RecipeCategory.sandwiches,
  RecipeCategory.burgers,
  RecipeCategory.salads,
  RecipeCategory.snacks,
  RecipeCategory.desserts,
  RecipeCategory.breakfast,
};

/// A main dish with less than this many grams of potatoes, grains, pasta or bread per serving is
/// meat or fish alone (cutlets, chops, goulash) and wants a side dish.
const minCarbGramsPerServing = 40;

/// Grams of potatoes, grains, pasta, bread and flour per serving.
int carbGramsPerServing(Recipe recipe, Map<String, Ingredient> ingredients) {
  var milliGrams = 0;
  for (final line in recipe.ingredients) {
    final product = ingredients[line.ingredientId];
    if (product == null || !_carbProducts.contains(product.id)) continue;
    final mass = line.quantity.convertTo(
      Dimension.mass,
      gramsPerLiter: product.gramsPerLiter,
      gramsPerPiece: product.gramsPerPiece,
    );
    if (mass != null) milliGrams += mass.milli;
  }
  return milliGrams ~/ (1000 * recipe.servings);
}

/// Whether the dish should be served with a side dish: it is not a soup, sandwich, salad and so on,
/// and it has hardly any potatoes, grains or pasta of its own.
bool needsSideDish(Recipe recipe, Map<String, Ingredient> ingredients) =>
    !recipe.categories.any(_completeCategories.contains) &&
    carbGramsPerServing(recipe, ingredients) < minCarbGramsPerServing;

/// Whether the dish has enough protein to be a lunch or dinner. Potatoes, rice or
/// buckwheat with vegetables alone, or a vegetable batter with one egg, is a side
/// dish. A product the catalog does not know counts for nothing.
bool hasProtein(Recipe recipe, Map<String, Ingredient> ingredients) =>
    proteinGramsPerServing(recipe, ingredients) >= minProteinGramsPerServing;
