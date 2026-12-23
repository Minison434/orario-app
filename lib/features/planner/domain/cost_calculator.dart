import '../../../core/money/money.dart';
import '../../../core/units/quantity.dart';
import '../../prices/domain/price.dart';
import '../../prices/domain/price_book.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';

/// Cost of a dish for a number of portions, counting only the used amount.
class DishCost {
  const DishCost({
    required this.totalUsed,
    required this.perServing,
    required this.missingIngredientIds,
    required this.worstConfidence,
    required this.oldestObservedAt,
    this.sourceRefs = const {},
    this.hasUnreadLines = false,
  });

  /// Cost of the used quantities for all requested portions.
  final Money totalUsed;

  /// [totalUsed] divided by portions, rounded half up.
  final Money perServing;

  /// Ingredients without a usable price (no price or unit mismatch).
  final Set<String> missingIngredientIds;

  /// Weakest confidence among used prices; null if no price was used.
  final Confidence? worstConfidence;

  /// Oldest observation date among used prices; null if none.
  final DateTime? oldestObservedAt;

  /// Where the used prices come from (for example {"silpo.ua", "демо"}).
  final Set<String> sourceRefs;

  /// The dish has recipe lines that were not read, so [totalUsed] is a lower bound.
  final bool hasUnreadLines;

  bool get isComplete => missingIngredientIds.isEmpty && !hasUnreadLines;
}

/// Quantity of one recipe ingredient needed for [portions] portions.
Quantity scaledQuantity(RecipeIngredient line, Recipe recipe, int portions) =>
    line.quantity.scale(portions, recipe.servings);

class CostCalculator {
  const CostCalculator({required this.priceBook, required this.ingredients});

  final PriceBook priceBook;
  final Map<String, Ingredient> ingredients;

  /// The part of [dishCost]'s total that comes from the lines of [ids], with
  /// the same rounding per line.
  Money usedCostOf(Recipe recipe, Set<String> ids, {required int portions, required String cityId}) {
    var total = Money.zero;
    for (final line in recipe.ingredients) {
      if (!ids.contains(line.ingredientId)) continue;
      final price = priceBook.cheapest(line.ingredientId, cityId);
      if (price == null) continue;
      final used = _used(line, recipe, portions, price);
      if (used != null) total += _lineCost(price, used);
    }
    return total;
  }

  /// The quantity of [line] in the unit of the pack; null if it cannot be converted.
  Quantity? _used(RecipeIngredient line, Recipe recipe, int portions, Price price) =>
      scaledQuantity(line, recipe, portions).convertTo(
        price.packSize.dimension,
        gramsPerLiter: ingredients[line.ingredientId]?.gramsPerLiter,
        gramsPerPiece: ingredients[line.ingredientId]?.gramsPerPiece,
      );

  Money _lineCost(Price price, Quantity used) =>
      price.shelfPrice.timesRatio(used.milli, price.packSize.milli);

  /// used cost = price_per_unit * used quantity (no packs rounding).
  DishCost dishCost(Recipe recipe, {required int portions, required String cityId}) {
    assert(portions > 0);
    var total = Money.zero;
    final missing = <String>{};
    Confidence? worst;
    DateTime? oldest;
    final sources = <String>{};

    for (final line in recipe.ingredients) {
      final price = priceBook.cheapest(line.ingredientId, cityId);
      final used = price == null ? null : _used(line, recipe, portions, price);
      if (price == null || used == null) {
        missing.add(line.ingredientId);
        continue;
      }
      total += _lineCost(price, used);
      sources.add(price.sourceRef);
      if (worst == null || price.confidence.index < worst.index) {
        worst = price.confidence;
      }
      if (oldest == null || price.observedAt.isBefore(oldest)) {
        oldest = price.observedAt;
      }
    }

    return DishCost(
      totalUsed: total,
      perServing: total.dividedBy(portions),
      missingIngredientIds: missing,
      worstConfidence: worst,
      oldestObservedAt: oldest,
      sourceRefs: sources,
      hasUnreadLines: recipe.hasUnreadLines,
    );
  }
}
