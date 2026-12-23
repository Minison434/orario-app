import '../../../core/money/money.dart';
import '../../../core/units/quantity.dart';
import '../../planner/domain/cost_calculator.dart';
import '../../planner/domain/meal_plan.dart';
import '../../prices/domain/price_book.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';
import '../../shopping/domain/shopping_list.dart';

/// An ingredient the recipe needs but the leftovers do not cover.
class MissingLine {
  const MissingLine({
    required this.ingredientId,
    required this.shortfall,
    this.extraCost,
  });

  final String ingredientId;

  /// How much is missing (in the unit of the price pack, or the recipe unit
  /// when there is no price).
  final Quantity shortfall;

  /// Cost of buying whole packs for the shortfall; null if no price exists.
  final Money? extraCost;
}

/// A dish that can be cooked fully or partly from leftovers.
class Suggestion {
  const Suggestion({
    required this.recipe,
    required this.portions,
    required this.coveredIngredientIds,
    required this.missing,
    required this.usedValue,
    this.useBy,
    this.isSimple = false,
  });

  final Recipe recipe;

  /// Number of portions the leftovers allow (full match) or the default.
  final int portions;
  final List<String> coveredIngredientIds;
  final List<MissingLine> missing;

  /// Value of the leftovers this dish would use.
  final Money usedValue;

  /// Approximate last day the leftovers it uses are still good (the earliest
  /// of them); null when no purchase date is known.
  final DateTime? useBy;

  /// A plain side (cooked rice, porridge, boiled potatoes): offered last.
  final bool isSimple;

  /// The leftovers spoil within [days] days of [today].
  bool spoilsSoon(DateTime today, {int days = 2}) =>
      useBy != null && useBy!.difference(dateOnly(today)).inDays <= days;

  bool get isFull => missing.isEmpty;

  int get lineCount => coveredIngredientIds.length + missing.length;

  /// Extra money for the missing whole packs (items without price count 0).
  Money get extraCost => missing.fold(
        Money.zero,
        (sum, m) => m.extraCost == null ? sum : sum + m.extraCost!,
      );
}

/// Suggests dishes from what stays after cooking the planned ones.
class LeftoverRecommender {
  const LeftoverRecommender({
    required this.priceBook,
    required this.ingredients,
    this.pantry = const {},
    this.maxMissing = 2,
    this.limit = 10,
  });

  final PriceBook priceBook;
  final Map<String, Ingredient> ingredients;

  /// Products that are always at home: a dish neither misses them nor counts
  /// as made of leftovers because of them.
  final Set<String> pantry;

  /// Partial matches may miss at most this many ingredients.
  final int maxMissing;
  final int limit;

  /// Suggestions for [recipes], ignoring [excludeRecipeIds] (already planned).
  ///
  /// Order: real dishes before plain sides (rice, porridge); then dishes that
  /// the leftovers cover fully; then those whose leftovers spoil first; then
  /// fewer missing ingredients; then more leftovers used.
  ///
  /// With [purchaseDate] each leftover gets a use-by date (purchase date plus
  /// the ingredient's shelf life) and dishes whose leftovers are already
  /// spoiled on [today] are dropped.
  List<Suggestion> recommend({
    required ShoppingList list,
    required Iterable<Recipe> recipes,
    required String cityId,
    Set<String> excludeRecipeIds = const {},
    DateTime? purchaseDate,
    DateTime? today,
  }) {
    final pool = <String, List<_Left>>{};
    for (final item in list.items) {
      final left = item.leftover;
      if (item.issue != ShoppingIssue.none || left == null || left.isZero) continue;
      pool.putIfAbsent(item.ingredientId, () => []).add(_Left(left, item));
    }
    if (pool.isEmpty) return const [];

    final result = <Suggestion>[];
    for (final recipe in recipes) {
      if (excludeRecipeIds.contains(recipe.id)) continue;
      final s = _best(recipe, pool, cityId, purchaseDate);
      if (s == null) continue;
      if (today != null && s.useBy != null && s.useBy!.isBefore(dateOnly(today))) continue;
      if (s.isFull ||
          (s.missing.length <= maxMissing &&
              s.coveredIngredientIds.length * 2 >= s.lineCount)) {
        result.add(s);
      }
    }

    result.sort((a, b) {
      if (a.isSimple != b.isSimple) return a.isSimple ? 1 : -1;
      if (a.isFull != b.isFull) return a.isFull ? -1 : 1;
      if (a.useBy != b.useBy) {
        if (a.useBy == null) return 1;
        if (b.useBy == null) return -1;
        final byDate = a.useBy!.compareTo(b.useBy!);
        if (byDate != 0) return byDate;
      }
      final byMissing = a.missing.length.compareTo(b.missing.length);
      if (byMissing != 0) return byMissing;
      return b.usedValue.kopecks.compareTo(a.usedValue.kopecks);
    });
    return result.length > limit ? result.sublist(0, limit) : result;
  }

  /// Largest number of portions (up to the recipe's servings) that leftovers
  /// cover completely; otherwise the default portions with missing lines.
  Suggestion? _best(
    Recipe recipe,
    Map<String, List<_Left>> pool,
    String cityId,
    DateTime? purchaseDate,
  ) {
    Suggestion? fallback;
    for (var p = recipe.servings; p >= 1; p--) {
      final s = _evaluate(recipe, p, pool, cityId, purchaseDate);
      if (s == null) return null;
      if (p == recipe.servings) fallback = s;
      if (s.isFull) return s;
    }
    return fallback;
  }

  Suggestion? _evaluate(
    Recipe recipe,
    int portions,
    Map<String, List<_Left>> pool,
    String cityId,
    DateTime? purchaseDate,
  ) {
    final covered = <String>[];
    final missing = <MissingLine>[];
    var used = Money.zero;
    DateTime? useBy;

    void noteUseBy(String id) {
      final shelf = ingredients[id]?.shelfLifeDays;
      if (purchaseDate == null || shelf == null) return;
      final d = dateOnly(purchaseDate).add(Duration(days: shelf));
      if (useBy == null || d.isBefore(useBy!)) useBy = d;
    }

    for (final line in recipe.ingredients) {
      if (pantry.contains(line.ingredientId)) continue;
      final need = scaledQuantity(line, recipe, portions);
      final density = ingredients[line.ingredientId]?.gramsPerLiter;
      final piece = ingredients[line.ingredientId]?.gramsPerPiece;
      final lefts = pool[line.ingredientId] ?? const <_Left>[];

      _Left? match;
      Quantity? needIn;
      for (final l in lefts) {
        final converted = need.convertTo(l.quantity.dimension,
            gramsPerLiter: density, gramsPerPiece: piece);
        if (converted != null) {
          match = l;
          needIn = converted;
          break;
        }
      }

      if (match != null && match.quantity.milli >= needIn!.milli) {
        covered.add(line.ingredientId);
        noteUseBy(line.ingredientId);
        final p = match.item.price!;
        used += p.shelfPrice.timesRatio(needIn.milli, p.packSize.milli);
        continue;
      }

      // Not enough leftovers: how much is missing and what it would cost.
      final have = match?.quantity.milli ?? 0;
      final dim = match?.quantity.dimension ?? need.dimension;
      final needInDim = match != null ? needIn! : need;
      final shortMilli = needInDim.milli - have;
      final shortfall = Quantity(shortMilli < 0 ? 0 : shortMilli, dim);
      missing.add(MissingLine(
        ingredientId: line.ingredientId,
        shortfall: shortfall,
        extraCost: _packsCost(line.ingredientId, shortfall, density, piece, cityId),
      ));
      if (match != null && have > 0) {
        noteUseBy(line.ingredientId);
        final p = match.item.price!;
        used += p.shelfPrice.timesRatio(have, p.packSize.milli);
      }
    }

    if (covered.isEmpty && missing.every((m) => m.shortfall.milli == 0)) return null;
    return Suggestion(
      recipe: recipe,
      portions: portions,
      coveredIngredientIds: covered,
      missing: missing,
      usedValue: used,
      useBy: useBy,
      isSimple: isSimpleDish(recipe),
    );
  }

  Money? _packsCost(
    String id,
    Quantity shortfall,
    int? density,
    int? piece,
    String cityId,
  ) {
    final price = priceBook.cheapest(id, cityId);
    if (price == null) return null;
    final inPackUnit =
        shortfall.convertTo(price.packSize.dimension,
            gramsPerLiter: density, gramsPerPiece: piece);
    if (inPackUnit == null) return null;
    var packs = (inPackUnit.milli + price.packSize.milli - 1) ~/ price.packSize.milli;
    if (packs < price.minPacks) packs = price.minPacks;
    return price.shelfPrice.times(packs);
  }
}

class _Left {
  const _Left(this.quantity, this.item);

  final Quantity quantity;
  final ShoppingItem item;
}

/// Ingredients that are always at hand and do not make a dish "a dish".
const _staples = {'salt', 'sunflower_oil', 'black_pepper', 'bay_leaf', 'sugar', 'butter', 'baking_powder'};

/// A plain side: a recipe from the "sides" category, or one with at most two
/// real ingredients (rice and milk, buckwheat and onion). The suggestions put
/// these last: "boil some rice" is not a meal idea.
bool isSimpleDish(Recipe recipe) {
  if (recipe.categories.contains(RecipeCategory.sides)) return true;
  final real = recipe.ingredients.where((l) => !_staples.contains(l.ingredientId)).length;
  return real <= 2;
}
