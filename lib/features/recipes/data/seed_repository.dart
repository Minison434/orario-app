import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/config/flavor.dart';
import '../../shopping/data/store_providers.dart';
import '../../stores/data/location_providers.dart';
import '../../stores/domain/price_city.dart';
import '../../stores/domain/store_location.dart';
import '../../shopping/domain/store_options.dart';
import '../../planner/domain/cost_calculator.dart';
import '../../prices/data/price_provider_factory.dart';
import '../../prices/domain/price.dart';
import '../../prices/domain/price_book.dart';
import '../../own_recipes/data/own_recipes_providers.dart';
import '../../own_recipes/data/photo_store.dart';
import '../../own_recipes/domain/known_products.dart';
import '../domain/ingredient.dart';
import '../domain/recipe.dart';
import 'seed_parser.dart';

/// Date the bundled demo prices were prepared.
final demoPricesDate = DateTime(2026, 10, 18);

const cities = [
  City(id: 'kyiv', name: 'Київ'),
  City(id: 'lviv', name: 'Львів'),
];

/// Everything loaded from `assets/seed/`.
class SeedData {
  const SeedData({
    required this.ingredients,
    required this.recipes,
    required this.prices,
    this.known = const KnownProducts(),
  });

  final Map<String, Ingredient> ingredients;
  final List<Recipe> recipes;
  final List<Price> prices;

  /// Common products without a price, for own recipes (see assets/seed/known_products.json).
  final KnownProducts known;

  Map<String, Recipe> get recipesById => {for (final r in recipes) r.id: r};
}

/// The bundled data only (assets); recipes of one's own are added on top of it.
final baseSeedProvider = FutureProvider<SeedData>((ref) async {
  final ingredients =
      parseIngredients(await rootBundle.loadString('assets/seed/ingredients.json'));
  final recipes =
      parseRecipes(await rootBundle.loadString('assets/seed/recipes.json'));
  final known =
      KnownProducts.parse(await rootBundle.loadString('assets/seed/known_products.json'));
  // All prices come through the PriceProvider selected in the app config.
  final source = ref.watch(appConfigProvider).priceSource;
  final provider = createPriceProvider(
    source,
    demoCsv: await rootBundle.loadString('assets/seed/prices_demo.csv'),
    observedAt: demoPricesDate,
    siteCsvs: source == PriceSourceType.siteCollection
        ? {
            for (final chain in SiteChain.all) chain: await rootBundle.loadString(chain.asset),
          }
        : null,
  );
  final prices = [
    for (final city in cities) ...await provider.loadPrices(city.id),
  ];
  return SeedData(ingredients: ingredients, recipes: recipes, prices: prices, known: known);
});

/// The bundled data plus the recipes the person wrote (and the products they
/// added): everything else in the app reads this one provider.
final seedDataProvider = FutureProvider<SeedData>((ref) async {
  final base = await ref.watch(baseSeedProvider.future);
  final own = await ref.watch(ownRecipesProvider.future);
  if (own.isEmpty) return base;
  // The folder of the photos is asked for only when some recipe has a photo.
  final photoDir = own.any((r) => r.photo != null) ? await ref.watch(photoDirProvider.future) : null;
  return SeedData(
    ingredients: {
      ...base.ingredients,
      for (final r in own) for (final i in r.customIngredients()) i.id: base.known.enrich(i),
    },
    recipes: [...base.recipes, for (final r in own) r.toRecipe(photoDir: photoDir)],
    prices: base.prices,
    known: base.known,
  );
});

/// The price city follows the user's place (nearest price list, else the
/// default one). There is no manual city choice any more.
final Provider<City> selectedCityProvider = Provider<City>((ref) {
  final place = ref.watch(userLocationProvider).value;
  final id = priceCityIdFor(place?.point);
  return cities.firstWhere((c) => c.id == id);
});

/// True when the person is far (over 100 km) from Kyiv, where the real prices were read: they are
/// approximate there. False without a known place.
final Provider<bool> pricesApproximateProvider = Provider<bool>((ref) {
  final place = ref.watch(userLocationProvider).value;
  if (place == null) return false;
  return distanceMeters(place.point, priceCityCenters[defaultPriceCityId]!) > 100000;
});

/// Prices of the chosen store (see the "Where to buy" cards): its own prices
/// plus demo prices for what it lacks. All prices before a store is known.
final Provider<PriceBook> priceBookProvider = Provider<PriceBook>((ref) {
  final data = ref.watch(seedDataProvider).value;
  if (data == null) return const PriceBook([]);
  final chain = ref.watch(activeChainProvider);
  if (chain == null) return PriceBook(data.prices);
  final inCity = data.prices
      .where((p) => p.cityId == ref.watch(selectedCityProvider).id)
      .toList();
  return PriceBook(pricesOfChain(inCity, chain));
});

/// Null until the seed data is loaded.
final costCalculatorProvider = Provider<CostCalculator?>((ref) {
  final data = ref.watch(seedDataProvider).value;
  if (data == null) return null;
  return CostCalculator(
    priceBook: ref.watch(priceBookProvider),
    ingredients: data.ingredients,
  );
});
