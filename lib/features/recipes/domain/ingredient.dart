import '../../../core/units/quantity.dart';
import '../../preferences/domain/food_tags.dart';

/// Store department used to group the shopping list.
enum Aisle { produce, dairy, meat, grocery, bakery, frozen, other }

/// Normalized ingredient from the reference catalog.
class Ingredient {
  const Ingredient({
    required this.id,
    required this.name,
    required this.aisle,
    this.gramsPerLiter,
    this.kcalPer100g,
    this.proteinPer100g,
    this.fatPer100g,
    this.carbsPer100g,
    this.gramsPerPiece,
    this.shelfLifeDays,
    this.allergens = const {},
    this.allergensKnown = true,
  });

  final String id;
  final String name;
  final Aisle aisle;

  /// Density, needed to convert between ml and g (for example oil is 920).
  final int? gramsPerLiter;

  /// Approximate energy per 100 g in kilocalories (as listed in recipes:
  /// dry rice and pasta are counted dry).
  final int? kcalPer100g;

  /// Protein, fat and carbs in grams per 100 g of the raw product, one decimal
  /// (from USDA SR Legacy). Null means no data.
  final double? proteinPer100g;
  final double? fatPer100g;
  final double? carbsPer100g;

  /// Mass of one piece in grams (an egg is about 55), for count units.
  final int? gramsPerPiece;

  /// Approximate days the product stays good after purchase (fridge for
  /// fresh food, unopened for shelf-stable ones). A rough guide, not a date
  /// printed on a pack.
  final int? shelfLifeDays;

  /// Allergens the product (in its usual form) may contain; empty means none known.
  final Set<Allergen> allergens;

  /// False for a product of one's own: nothing is known about its allergens.
  final bool allergensKnown;
}

/// One ingredient line of a recipe (quantity for the recipe's [Recipe.servings]).
class RecipeIngredient {
  const RecipeIngredient({
    required this.ingredientId,
    required this.quantity,
    this.displayUnit,
  });

  final String ingredientId;
  final Quantity quantity;

  /// Unit shown to the user (for example tablespoons); null means base unit.
  final Unit? displayUnit;
}
