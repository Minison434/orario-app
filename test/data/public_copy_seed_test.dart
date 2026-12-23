// The bundled seed of the public copy: 15 recipes, demo prices only, no store lists.
// Loads the seed the same way as the screenshot generator (test/screens/shot_data.dart).
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/nutrition/data/nutrition_providers.dart';
import 'package:my_app/features/planner/data/auto_plan_provider.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/portion/data/portion_providers.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/stores/data/store_parser.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _recipeIds = [
  'borscht', 'oatmeal_apple', 'cheese_omelette', 'buckwheat_mushrooms', 'chicken_rice_veg',
  'pasta_tomato', 'mashed_potatoes', 'syrnyky', 'cucumber_tomato_salad', 'pork_pilaf',
  'lentil_soup', 'pumpkin_soup', 'greek_salad', 'charlotte', 'burrito_beef_beans',
];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeedData seed;

  setUpAll(() async {
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(
        const AppConfig(flavor: Flavor.dev, priceSource: PriceSourceType.siteCollection),
      ),
    ]);
    seed = await container.read(baseSeedProvider.future);
    container.dispose();
  });

  test('the public copy has exactly 15 recipes', () {
    expect(seed.recipes.map((r) => r.id).toList()..sort(), [..._recipeIds]..sort());
  });

  test('every price of the public copy is a demo price', () {
    expect(seed.prices, isNotEmpty);
    expect(seed.prices.every((p) => p.confidence == Confidence.demo), isTrue);
  });

  test('the store lists of the public copy are empty', () {
    for (final chain in ['silpo', 'fora', 'novus', 'atb']) {
      final text = File('assets/seed/stores_$chain.json').readAsStringSync();
      expect(parseStores(text), isEmpty, reason: chain);
    }
  });

  test('auto plan fills the whole week with the default settings', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      // Monday: the whole week is ahead.
      todayProvider.overrideWithValue(DateTime.utc(2026, 12, 21)),
    ]);
    addTearDown(container.dispose);
    await container.read(seedDataProvider.future);
    await container.read(mealPlanProvider.future);
    await container.read(familyProvider.future);
    await container.read(portionProfileProvider.future);
    await container.read(foodPreferencesProvider.future);
    await container.read(calorieGoalProvider.future);
    await container.read(budgetProvider.future);
    container.listen(autoPlanProvider(0), (_, _) {});
    final outcome = container.read(autoPlanProvider(0));
    expect(outcome.problem, isNull);
    final result = outcome.result!;
    final meals = FoodPreferences.defaults.meals.length;
    expect(result.totalSlots, 7 * meals);
    expect(result.filledSlots, result.totalSlots, reason: 'empty slots left');
    // A meal can hold a side dish as a second entry, so the slots are counted, not the entries.
    expect({for (final e in result.entries) (e.date, e.meal)}.length, 7 * meals, reason: 'empty meal');
    expect({for (final e in result.entries) e.date}.length, 7, reason: 'an empty day');
  });

  test('the cost of every recipe of the public copy is complete', () {
    final calc = CostCalculator(
      priceBook: PriceBook(seed.prices),
      ingredients: seed.ingredients,
    );
    for (final r in seed.recipes) {
      final cost = calc.dishCost(r, portions: r.servings, cityId: 'kyiv');
      expect(cost.missingIngredientIds, isEmpty, reason: r.id);
    }
  });
}
