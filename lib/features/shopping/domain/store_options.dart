import '../../../core/money/money.dart';
import '../../planner/domain/meal_plan.dart';
import '../../prices/domain/price.dart';
import '../../prices/domain/price_book.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';
import 'shopping_list.dart';
import 'shopping_list_builder.dart';

/// Chain id of a price: the part of the store id before the first "_"
/// (`silpo_kyiv` is chain `silpo`, `demo_lviv` is chain `demo`).
String chainOf(Price p) => p.storeId.split('_').first;

const demoChain = 'demo';

/// Prices to use for [chainId]: its own prices plus demo prices for the
/// ingredients that chain has no price for. [cityPrices] are the prices of
/// one city.
List<Price> pricesOfChain(List<Price> cityPrices, String chainId) {
  final own = cityPrices.where((p) => chainOf(p) == chainId).toList();
  if (chainId == demoChain) return own;
  final covered = {for (final p in own) p.ingredientId};
  return [
    ...own,
    ...cityPrices.where(
      (p) => chainOf(p) == demoChain && !covered.contains(p.ingredientId),
    ),
  ];
}

/// Chains that have real (non-demo) prices, sorted by id.
List<String> realChains(List<Price> cityPrices) => {
      for (final p in cityPrices)
        if (chainOf(p) != demoChain) chainOf(p),
    }.toList()
      ..sort();

/// Known chains in display order; unknown chains go after them.
const chainOrder = ['silpo', 'fora', 'novus', 'atb'];

/// Orders chain ids by [chainOrder], then unknown ids alphabetically.
int compareChains(String a, String b) {
  final ia = chainOrder.indexOf(a);
  final ib = chainOrder.indexOf(b);
  final ka = ia < 0 ? chainOrder.length : ia;
  final kb = ib < 0 ? chainOrder.length : ib;
  if (ka != kb) return ka.compareTo(kb);
  return a.compareTo(b);
}

/// One way to buy the planned list: a chain with the list's total there.
class StoreOption {
  const StoreOption({
    required this.chainId,
    required this.cityId,
    required this.list,
    required this.demoItems,
  });

  final String chainId;
  final String cityId;

  /// The shopping list priced with this chain's prices (whole packs).
  final ShoppingList list;

  /// Items this chain has no price for; they are counted with demo prices.
  final int demoItems;

  bool get isDemo => chainId == demoChain;

  Money get total => list.purchaseTotal;

  int get itemCount => list.items.length;

  /// Items with an own price at this chain (not a demo filler, not unpriced).
  int get ownItems =>
      list.items.where((i) => i.price != null && chainOf(i.price!) == chainId).length;

  /// Items that have a product page of this chain ("open in store").
  List<ShoppingItem> get linkedItems => [
        for (final i in list.items)
          if (i.price?.sourceUrl != null) i,
      ];
}

/// Builds one option per chain that has real prices in [cityId]; if there
/// are none, a single demo option. Options with fewer demo-priced items come
/// first, then the lowest total. Items a chain does not sell are priced with
/// demo prices and counted in [StoreOption.demoItems], so totals stay
/// comparable but honest.
List<StoreOption> buildStoreOptions({
  required MealPlan plan,
  required DateRange range,
  required String cityId,
  required List<Price> prices,
  required Map<String, Ingredient> ingredients,
  required Map<String, Recipe> recipes,
  Set<String> pantry = const {},
}) {
  final inCity = prices.where((p) => p.cityId == cityId).toList();
  final chains = realChains(inCity);

  StoreOption optionFor(String chainId) {
    final list = ShoppingListBuilder(
      priceBook: PriceBook(pricesOfChain(inCity, chainId)),
      ingredients: ingredients,
      recipes: recipes,
      pantry: pantry,
    ).build(plan, cityId: cityId, range: range);
    final demoItems = chainId == demoChain
        ? 0
        : list.items
            .where((i) => i.price != null && chainOf(i.price!) == demoChain)
            .length;
    return StoreOption(
      chainId: chainId,
      cityId: cityId,
      list: list,
      demoItems: demoItems,
    );
  }

  final options = [
    for (final c in chains.isEmpty ? [demoChain] : chains) optionFor(c),
  ]..sort((a, b) {
      final byDemo = a.demoItems.compareTo(b.demoItems);
      if (byDemo != 0) return byDemo;
      final byTotal = a.total.compareTo(b.total);
      return byTotal != 0 ? byTotal : compareChains(a.chainId, b.chainId);
    });
  return options;
}

/// Chain to show when the person has not chosen one. If [weekOptions] (the
/// plan's options) has items, its first option wins. Otherwise the real chain
/// with the most distinct ingredients priced; ties go to the nearest chain
/// ([distances], missing = infinity), then to [compareChains]. No real chain
/// gives [demoChain].
String defaultChain({
  required List<StoreOption> weekOptions,
  required List<Price> cityPrices,
  Map<String, double> distances = const {},
}) {
  if (weekOptions.isNotEmpty && weekOptions.first.itemCount > 0) {
    return weekOptions.first.chainId;
  }
  final chains = realChains(cityPrices);
  if (chains.isEmpty) return demoChain;
  int coverage(String chain) => {
        for (final p in cityPrices)
          if (chainOf(p) == chain) p.ingredientId,
      }.length;
  final sorted = [...chains]..sort((a, b) {
      final byCoverage = coverage(b).compareTo(coverage(a));
      if (byCoverage != 0) return byCoverage;
      final byDistance = (distances[a] ?? double.infinity)
          .compareTo(distances[b] ?? double.infinity);
      return byDistance != 0 ? byDistance : compareChains(a, b);
    });
  return sorted.first;
}
