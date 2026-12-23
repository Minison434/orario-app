import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/nutrition/data/nutrition_providers.dart';
import 'package:my_app/features/own_recipes/domain/known_products.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/planner/data/auto_plan_provider.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/portion/data/portion_providers.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/preferences/domain/recipe_fit.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _beet = Ingredient(id: 'beet', name: 'Буряк', aisle: Aisle.produce, kcalPer100g: 43);
const _mine = Ingredient(id: 'own_p_1', name: 'Мій соус', aisle: Aisle.other, allergensKnown: false);
const _ingredients = {'beet': _beet, 'own_p_1': _mine};
const _avoid = FoodPreferences(allergens: {Allergen.nuts});

Recipe _recipe(String id, {bool own = true, bool unread = false, String product = 'beet'}) => Recipe(
      id: id,
      title: 'Страва $id',
      servings: 2,
      minutes: 30,
      ingredients: [RecipeIngredient(ingredientId: product, quantity: Quantity.of(100, Unit.g))],
      steps: const ['Зваріть.'],
      isOwn: own,
      hasUnreadLines: unread,
    );

Future<ProviderContainer> _container(WidgetTester tester, List<Recipe> recipes, FoodPreferences prefs) async {
  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(overrides: [
    appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
    todayProvider.overrideWithValue(DateTime.utc(2026, 12, 23)),
    seedDataProvider.overrideWith(
      (ref) async => SeedData(ingredients: _ingredients, recipes: recipes, prices: const []),
    ),
  ]);
  addTearDown(container.dispose);
  await tester.runAsync(() async {
    await container.read(seedDataProvider.future);
    await container.read(mealPlanProvider.future);
    await container.read(familyProvider.future);
    await container.read(portionProfileProvider.future);
    await container.read(foodPreferencesProvider.future);
    await container.read(calorieGoalProvider.future);
    await container.read(budgetProvider.future);
    await container.read(foodPreferencesProvider.notifier).save(prefs);
  });
  return container;
}

void main() {
  test('what is unverified', () {
    expect(allergensUnverified(_recipe('a'), _ingredients), isFalse);
    expect(allergensUnverified(_recipe('a', product: 'own_p_1'), _ingredients), isTrue);
    expect(allergensUnverified(_recipe('a', product: 'gone'), _ingredients), isTrue);
    expect(allergensUnverified(_recipe('a', unread: true), _ingredients), isTrue);
    expect(allergensUnverified(_recipe('a', own: false, product: 'gone'), _ingredients), isFalse);
  });

  test('auto fit refuses an unverified dish only when an allergen is avoided', () {
    for (final r in [_recipe('a', unread: true), _recipe('b', product: 'own_p_1')]) {
      expect(recipeFits(r, _ingredients, _avoid), isTrue);
      expect(recipeFitsAuto(r, _ingredients, _avoid), isFalse);
      expect(recipeFitsAuto(r, _ingredients, FoodPreferences.defaults), isTrue);
    }
    expect(recipeFitsAuto(_recipe('c'), _ingredients, _avoid), isTrue);
  });

  test('own products are unchecked, dictionary products are checked', () {
    const own = OwnRecipe(
      id: 'own_1',
      title: 'Т',
      servings: 1,
      minutes: 1,
      lines: [],
      steps: [],
      customs: {'own_p_1': 'Мій соус', 'own_p_k_peanuts': 'Арахіс'},
    );
    final known = KnownProducts.parse(File('assets/seed/known_products.json').readAsStringSync());
    final [mine, peanuts] = own.customIngredients();
    expect(mine.allergensKnown, isFalse);
    expect(known.enrich(mine).allergensKnown, isFalse);
    expect(known.enrich(peanuts).allergensKnown, isTrue);
  });

  testWidgets('the catalog filter still shows an unverified dish, the automatic one does not', (tester) async {
    final dish = _recipe('a', unread: true);
    final container = await _container(tester, [dish], _avoid);
    expect(container.read(recipeFitProvider)(dish), isTrue);
    expect(container.read(recipeAutoFitProvider)(dish), isFalse);
  });

  testWidgets('auto plan does not take unverified dishes when an allergen is avoided', (tester) async {
    final dishes = [_recipe('a', unread: true), _recipe('b', product: 'own_p_1')];
    final container = await _container(tester, dishes, _avoid);
    container.listen(autoPlanProvider(0), (_, _) {});
    expect(container.read(autoPlanProvider(0)).problem, AutoPlanProblem.noDishes);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('auto plan takes them when no allergen is avoided', (tester) async {
    final dishes = [_recipe('a', unread: true), _recipe('b', product: 'own_p_1')];
    final container = await _container(tester, dishes, FoodPreferences.defaults);
    container.listen(autoPlanProvider(0), (_, _) {});
    expect(container.read(autoPlanProvider(0)).result!.entries, isNotEmpty);
    await tester.pump(const Duration(seconds: 1));
  });
}
