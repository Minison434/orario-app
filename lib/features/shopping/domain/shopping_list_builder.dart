import '../../../core/money/money.dart';
import '../../../core/units/quantity.dart';
import '../../planner/domain/cost_calculator.dart';
import '../../planner/domain/batch_plan.dart';
import '../../planner/domain/meal_plan.dart';
import '../../prices/domain/price_book.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';
import 'shopping_list.dart';

/// Builds a shopping list from a week plan: merges duplicates, converts units
/// to the pack unit and rounds up to whole packs.
class ShoppingListBuilder {
  const ShoppingListBuilder({
    required this.priceBook,
    required this.ingredients,
    required this.recipes,
    this.pantry = const {},
  });

  final PriceBook priceBook;
  final Map<String, Ingredient> ingredients;
  final Map<String, Recipe> recipes;

  /// Ingredient ids that are always at home ("Є вдома").
  final Set<String> pantry;

  /// Shopping list for [range] (a day, a week, a month). Without [range] the
  /// whole plan is used. Packs are rounded up once for the whole range, so a
  /// month list is cheaper than four week lists but needs longer storage.
  ShoppingList build(MealPlan plan, {required String cityId, DateRange? range}) {
    // Merge by ingredient and measured dimension.
    final merged = <(String, Dimension), Quantity>{};
    final entries = range == null ? plan.entries : entriesBoughtIn(plan, range);
    var hasUnreadLines = false;
    for (final entry in entries) {
      final recipe = recipes[entry.recipeId];
      if (recipe == null) continue;
      if (recipe.hasUnreadLines) hasUnreadLines = true;
      for (final line in recipe.ingredients) {
        final qty = scaledQuantity(line, recipe, entry.portions);
        final price = priceBook.cheapest(line.ingredientId, cityId);
        final target = price?.packSize.dimension ?? qty.dimension;
        final converted = qty.convertTo(
          target,
          gramsPerLiter: ingredients[line.ingredientId]?.gramsPerLiter,
          gramsPerPiece: ingredients[line.ingredientId]?.gramsPerPiece,
        );
        // If conversion is impossible keep the original dimension separately.
        final key = (line.ingredientId, converted == null ? qty.dimension : target);
        final value = converted ?? qty;
        merged[key] = merged.containsKey(key) ? merged[key]! + value : value;
      }
    }

    final items = <ShoppingItem>[];
    final atHome = <ShoppingItem>[];
    merged.forEach((key, needed) {
      final ingredient = ingredients[key.$1];
      final price = priceBook.cheapest(key.$1, cityId);
      final name = ingredient?.name ?? key.$1;
      final aisle = ingredient?.aisle ?? Aisle.other;
      final alt = _alternate(ingredient, needed);

      if (pantry.contains(key.$1)) {
        atHome.add(ShoppingItem(
          ingredientId: key.$1,
          name: name,
          aisle: aisle,
          needed: needed,
          issue: ShoppingIssue.none,
        ));
      } else if (price == null) {
        items.add(ShoppingItem(
          ingredientId: key.$1,
          name: name,
          aisle: aisle,
          needed: needed,
          alternate: alt,
          issue: ShoppingIssue.noPrice,
        ));
      } else if (price.packSize.dimension != needed.dimension) {
        items.add(ShoppingItem(
          ingredientId: key.$1,
          name: name,
          aisle: aisle,
          needed: needed,
          alternate: alt,
          issue: ShoppingIssue.unitMismatch,
        ));
      } else {
        // You cannot buy 50 g from a 100 g pack, and some products have a
        // minimum order: always whole packs, never below the minimum.
        final wholePacks = ceilDiv(needed.milli, price.packSize.milli);
        final packs = wholePacks < price.minPacks ? price.minPacks : wholePacks;
        items.add(ShoppingItem(
          ingredientId: key.$1,
          name: name,
          aisle: aisle,
          needed: needed,
          alternate: alt,
          issue: ShoppingIssue.none,
          price: price,
          packs: packs,
          cost: price.shelfPrice.times(packs),
        ));
      }
    });

    return ShoppingList(items: items, atHome: atHome, hasUnreadLines: hasUnreadLines);
  }
}

/// The same quantity in the other measure: grams <-> pieces, through the
/// piece weight. Null for volume or when the ingredient has no piece weight.
Quantity? _alternate(Ingredient? ingredient, Quantity needed) {
  final target = switch (needed.dimension) {
    Dimension.mass => Dimension.count,
    Dimension.count => Dimension.mass,
    Dimension.volume => null,
  };
  if (target == null || ingredient?.gramsPerPiece == null) return null;
  return needed.convertTo(target, gramsPerPiece: ingredient!.gramsPerPiece);
}
