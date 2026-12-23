import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/auto_plan.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/plan_store.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/prices/presentation/price_label.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/shopping/data/shopping_period.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';
import 'package:my_app/features/shopping/data/store_providers.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/fixtures.dart';

/// Plan store driven by the test: [push] is "the plan changed".
class _FakePlanStore implements PlanStore {
  final _controller = StreamController<List<PlanEntry>>();

  void push(List<PlanEntry> entries) => _controller.add(entries);

  void close() => _controller.close();

  @override
  Stream<List<PlanEntry>> watch() => _controller.stream;

  @override
  Future<void> save(List<PlanEntry> entries) async {}
}

/// A container with the seed data loaded, today = 2026-10-19 and the given plan.
Future<ProviderContainer> _containerWith(List<PlanEntry> entries) async {
  final store = _FakePlanStore()..push(entries);
  final c = ProviderContainer(overrides: [
    appConfigProvider.overrideWithValue(
      const AppConfig(flavor: Flavor.dev, priceSource: PriceSourceType.siteCollection),
    ),
    todayProvider.overrideWithValue(DateTime.utc(2026, 10, 19)),
    planStoreProvider.overrideWithValue(store),
  ]);
  addTearDown(c.dispose);
  addTearDown(store.close);
  await c.read(seedDataProvider.future);
  await c.read(mealPlanProvider.future);
  return c;
}

void main() {
  setUpAll(() {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
  });

  test('E9 active chain does not depend on the planner view or the shopping period', () async {
    final seed = await (await _containerWith(const [])).read(seedDataProvider.future);
    final recipe = seed.recipes.first;
    // A dish only in the NEXT week (2026-10-27), and a dish in the CURRENT week (2026-10-20).
    for (final dishDay in [DateTime.utc(2026, 10, 27), DateTime.utc(2026, 10, 20)]) {
      final c = await _containerWith([
        PlanEntry(
          date: dishDay,
          meal: MealType.dinner,
          recipeId: recipe.id,
          portions: 2,
        ),
      ]);
      final chain = c.read(activeChainProvider);
      expect(chain, isNotNull);
      final cost = c
          .read(costCalculatorProvider)!
          .dishCost(recipe, portions: 2, cityId: 'kyiv')
          .perServing;

      c.read(plannerViewProvider.notifier)
        ..goToDay(DateTime.utc(2026, 10, 27))
        ..setPeriod(PlanPeriod.month);
      expect(c.read(activeChainProvider), chain);
      expect(
        c.read(costCalculatorProvider)!.dishCost(recipe, portions: 2, cityId: 'kyiv').perServing,
        cost,
      );

      c.read(shoppingPeriodProvider.notifier).select(ShoppingPeriod.nextWeek);
      expect(c.read(activeChainProvider), chain);
      expect(
        c.read(costCalculatorProvider)!.dishCost(recipe, portions: 2, cityId: 'kyiv').perServing,
        cost,
      );
      c.read(shoppingPeriodProvider.notifier).select(ShoppingPeriod.today);
      expect(c.read(activeChainProvider), chain);
      expect(
        c.read(costCalculatorProvider)!.dishCost(recipe, portions: 2, cityId: 'kyiv').perServing,
        cost,
      );
    }
  });

  test('E10 dish cost uses the regular price, not the promo one', () {
    // Promo: 80 UAH per 100 g pack, regular price 100 UAH.
    final promo = Price(
      ingredientId: 'beet',
      storeId: 'store1',
      cityId: kyiv,
      price: const Money(8000),
      regularPrice: const Money(10000),
      packSize: Quantity.of(100, Unit.g),
      observedAt: observed,
      sourceType: PriceSourceType.manualCsv,
      sourceRef: 'демо',
      confidence: Confidence.demo,
    );
    final salad = Recipe(
      id: 'beet_salad',
      title: 'Салат',
      servings: 1,
      minutes: 10,
      ingredients: [
        RecipeIngredient(ingredientId: 'beet', quantity: Quantity.of(100, Unit.g)),
      ],
      steps: const ['Нарізати.'],
    );

    final calc = CostCalculator(
      priceBook: PriceBook([promo]),
      ingredients: ingredients,
    );
    final dish = calc.dishCost(salad, portions: 1, cityId: kyiv);
    expect(dish.totalUsed, const Money(10000));

    final builder = ShoppingListBuilder(
      priceBook: PriceBook([promo]),
      ingredients: ingredients,
      recipes: {salad.id: salad},
    );
    final list = builder.build(
      plan([entry(salad.id, 1)]),
      cityId: kyiv,
    );
    expect(list.purchaseTotal, const Money(10000));
  });

  test('E11 prices older than 30 days say the month', () {
    // Today is 2026-12-22, the prices are from 2026-10-18: more than 30 days.
    final label = priceLabelFrom(
      sources: {'silpo.ua'},
      date: DateTime(2026, 10, 18),
      today: DateTime(2026, 12, 22),
    );
    expect(label, contains('ціни не оновлювалися з жовтня'));
  });

  test('E12 auto plan flags an incomplete total', () {
    final input = AutoPlanInput(
      days: [DateTime.utc(2026, 10, 12), DateTime.utc(2026, 10, 13)],
      meals: const [MealType.lunch, MealType.dinner],
      recipes: [borscht, omelette],
      portions: 2,
      dailyKcal: 2000,
      kcalPerServing: (_) => 400,
      // No known cost for any dish: the total of the plan is incomplete.
      dishCostPerServing: (_) => null,
      purchaseCost: (_) => Money.zero,
    );
    final result = buildAutoPlan(input);
    expect(result.purchaseIncomplete, isTrue);
  });

  test('E13 a bought mark does not survive a bigger amount', () {
    final range = DateRange.week(DateTime.utc(2026, 10, 12));
    final small = ShoppingItem(
      ingredientId: 'beet',
      name: 'Буряк',
      aisle: Aisle.produce,
      needed: Quantity.of(100, Unit.g),
      issue: ShoppingIssue.none,
    );
    final big = ShoppingItem(
      ingredientId: 'beet',
      name: 'Буряк',
      aisle: Aisle.produce,
      needed: Quantity.of(200, Unit.g),
      issue: ShoppingIssue.none,
    );
    // Marked "bought" for 100 g must not count as bought for 200 g.
    expect(itemKey(range, small), isNot(equals(itemKey(range, big))));
  });
}
