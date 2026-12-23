// R3: tests for bugs that are not fixed yet. They must compile now and fail
// now; after the fix they pass. Nothing here changes lib/.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/s_s4.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/money/money_format.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/app.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/own_recipes/data/own_recipes_providers.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/planner/data/auto_plan_provider.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/presentation/day_view.dart';
import 'package:my_app/features/planner/presentation/plan_bars.dart';
import 'package:my_app/features/planner/presentation/summary_card.dart';
import 'package:my_app/features/planner/presentation/week_view.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/preferences/domain/recipe_fit.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recommendations/data/recommendation_providers.dart';
import 'package:my_app/features/shopping/data/shopping_period.dart';
import 'package:my_app/features/shopping/presentation/shopping_screen.dart';
import 'package:my_app/features/today/presentation/today_cards.dart';
import 'package:my_app/features/today/presentation/today_hero.dart';
import 'package:my_app/features/today/presentation/today_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/shot_data.dart';

final _today = DateTime.utc(2026, 10, 14);

SeedData? _seed;

const _unpricedRecipeId = 'r3_unpriced';
const _unpricedIngredientId = 'r3_no_price';

PlanEntry _entry(int day, MealType meal, String recipeId, {int portions = 2}) => PlanEntry(
      date: DateTime.utc(2026, 10, day),
      meal: meal,
      recipeId: recipeId,
      portions: portions,
    );

/// The bundled seed plus one dish whose only ingredient has no price anywhere.
SeedData _withUnpriced(SeedData s) => SeedData(
      ingredients: {
        ...s.ingredients,
        _unpricedIngredientId: const Ingredient(
          id: _unpricedIngredientId,
          name: 'Тестовий продукт без ціни',
          aisle: Aisle.other,
        ),
      },
      recipes: [
        ...s.recipes,
        Recipe(
          id: _unpricedRecipeId,
          title: 'Страва без ціни',
          servings: 2,
          minutes: 10,
          ingredients: [
            RecipeIngredient(
              ingredientId: _unpricedIngredientId,
              quantity: Quantity.of(100, Unit.g),
            ),
          ],
          steps: const ['Приготувати.'],
        ),
      ],
      prices: s.prices,
    );

Future<SeedData> _seedOf(WidgetTester tester, {bool unpriced = false}) async {
  _seed ??= (await tester.runAsync(loadShotSeed))!;
  return unpriced ? _withUnpriced(_seed!) : _seed!;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _launch(WidgetTester tester, SeedData seed) async {
  await tester.binding.setSurfaceSize(const Size(420, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(_today),
      baseSeedProvider.overrideWith((ref) => seed),
    ],
    child: const OrarioApp(),
  ));
  await _settle(tester);
}

Future<void> _openPlanner(WidgetTester tester) async {
  await tester.tap(find.text(S.planner).last);
  await _settle(tester);
}

/// "1 700" with a non-breaking space, as the app groups numbers.
String _grouped(int n) =>
    n < 1000 ? '$n' : '${n ~/ 1000}\u00A0${(n % 1000).toString().padLeft(3, '0')}';

/// Totals of [dishes] (2 portions each, on [_today]) exactly as the app prices
/// them when its plan holds these dishes: the price chain is chosen from the
/// plan, so every candidate set is priced with its own plan. Null if a dish
/// has no full price.
Future<List<Money>?> _pricesUnderPlan(SeedData seed, List<Recipe> dishes) async {
  const meals = [MealType.breakfast, MealType.lunch, MealType.dinner];
  SharedPreferences.setMockInitialValues({
    'meal_plan_v1': encodePlan([
      for (var i = 0; i < dishes.length; i++)
        PlanEntry(date: _today, meal: meals[i], recipeId: dishes[i].id, portions: 2),
    ]),
  });
  final c = ProviderContainer(overrides: [
    appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
    todayProvider.overrideWithValue(_today),
    baseSeedProvider.overrideWith((ref) => seed),
  ]);
  try {
    await c.read(seedDataProvider.future);
    await c.read(mealPlanProvider.future);
    final calc = c.read(costCalculatorProvider)!;
    final city = c.read(selectedCityProvider).id;
    final out = <Money>[];
    for (final r in dishes) {
      final cost = calc.dishCost(r, portions: 2, cityId: city);
      if (!cost.isComplete || cost.totalUsed.kopecks <= 0) return null;
      out.add(cost.totalUsed);
    }
    return out;
  } finally {
    c.dispose();
  }
}

/// True when the rounded sum of [ms] differs from the sum of their shown rows.
bool _differs(List<Money> ms) {
  var raw = 0;
  var shown = 0;
  for (final m in ms) {
    raw += m.kopecks;
    shown += m.asShown.kopecks;
  }
  return Money(raw).asShown.kopecks != shown;
}

/// Two or three priced dishes (2 portions each) whose rounded sum differs
/// from the sum of their rounded prices, priced under their own plan. Empty
/// when none is found.
Future<List<Recipe>> _roundingCombo(SeedData seed) async {
  final pool = <Recipe>[];
  for (final r in seed.recipes) {
    if (await _pricesUnderPlan(seed, [r]) != null) pool.add(r);
  }
  for (var i = 0; i < pool.length; i++) {
    for (var j = i + 1; j < pool.length; j++) {
      final pair = [pool[i], pool[j]];
      final ps = await _pricesUnderPlan(seed, pair);
      if (ps != null && _differs(ps)) return pair;
    }
  }
  for (var i = 0; i < pool.length; i++) {
    for (var j = i + 1; j < pool.length; j++) {
      for (var k = j + 1; k < pool.length; k++) {
        final triple = [pool[i], pool[j], pool[k]];
        final ps = await _pricesUnderPlan(seed, triple);
        if (ps != null && _differs(ps)) return triple;
      }
    }
  }
  return const [];
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues(const {}));

  // 1) Allergens: no suggestion is a dish the person avoids.
  test('1: a leftover suggestion never contains a dish the person avoids', () async {
    final seed = await loadShotSeed();
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([_entry(14, MealType.dinner, 'borscht')]),
    });
    final c = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(_today),
      baseSeedProvider.overrideWith((ref) => seed),
    ]);
    addTearDown(c.dispose);
    await c.read(seedDataProvider.future);
    await c.read(mealPlanProvider.future);
    await c.read(foodPreferencesProvider.future);

    final before = c.read(recommendationsProvider);
    expect(before, isNotEmpty, reason: 'без алергенів мають бути пропозиції, інакше тест порожній');
    final victim = before.firstWhere(
      (s) => allergensOf(s.recipe, seed.ingredients).isNotEmpty,
      orElse: () => throw TestFailure('жодна пропозиція не має алергенів'),
    );
    final allergens = allergensOf(victim.recipe, seed.ingredients);

    await c.read(foodPreferencesProvider.notifier).save(FoodPreferences(allergens: allergens));
    await c.read(foodPreferencesProvider.future);
    final fits = c.read(recipeFitProvider);
    expect(fits(victim.recipe), isFalse, reason: 'пропозиція мала стати недоступною');

    final after = c.read(recommendationsProvider);
    expect(
      [for (final s in after) if (!fits(s.recipe)) s.recipe.title],
      isEmpty,
      reason: 'у пропозиціях не має бути страв, яких людина уникає',
    );
  });

  test('1b: with allergens chosen, an own recipe with unread lines is not suggested', () async {
    final seed = await loadShotSeed();
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([_entry(14, MealType.dinner, 'borscht')]),
    });
    final c = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(_today),
      baseSeedProvider.overrideWith((ref) => seed),
    ]);
    addTearDown(c.dispose);
    await c.read(seedDataProvider.future);
    await c.read(mealPlanProvider.future);
    await c.read(foodPreferencesProvider.future);

    await c.read(ownRecipesProvider.notifier).save(const OwnRecipe(
          id: 'own_unread',
          title: 'Тест',
          servings: 1,
          minutes: 5,
          lines: [OwnLine(ingredientId: 'cabbage', amount: 50, unit: Unit.g)],
          steps: ['Змішайте'],
          skipped: ['жменя горіхів'],
        ));
    await c.read(seedDataProvider.future);
    List<String> ids() => [for (final s in c.read(recommendationsProvider)) s.recipe.id];
    expect(ids(), contains('own_unread'));

    await c.read(foodPreferencesProvider.notifier).save(const FoodPreferences(allergens: {Allergen.nuts}));
    expect(ids(), isNot(contains('own_unread')));
  });

  // 3) Покупки → період «Сьогодні» shows the same sum as Today.
  testWidgets('3: Покупки, період «Сьогодні» показує ту саму суму, що Сьогодні', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([_entry(14, MealType.breakfast, 'oatmeal_apple')]),
    });
    await _launch(tester, await _seedOf(tester));
    final container = ProviderScope.containerOf(tester.element(find.byType(TodayScreen)));
    final total = container.read(periodSummaryForProvider(DateRange.day(_today)))!.purchaseTotal;

    expect(container.read(shoppingPeriodProvider), isNot(ShoppingPeriod.today));
    await tester.tap(find.text(S.shopping).last);
    await _settle(tester);
    await tester.ensureVisible(find.byKey(const ValueKey('shop_period_today')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('shop_period_today')));
    await _settle(tester);

    expect(container.read(shoppingPeriodProvider), ShoppingPeriod.today);
    expect(find.byType(ShoppingScreen), findsOneWidget);
    expect(find.textContaining(total.uah), findsWidgets, reason: 'список покупок показує суму з копійками');
  });

  // 3b) No budget: the shopping list has no receipt card; the note about the prices stays as text.
  testWidgets('3b: без бюджета в Покупках немає чека, сноска про ціни видна', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([_entry(14, MealType.lunch, _unpricedRecipeId)]),
    });
    await _launch(tester, await _seedOf(tester, unpriced: true));

    await tester.tap(find.text(S.shopping).last);
    await _settle(tester);
    expect(find.byType(ReceiptCard), findsNothing);
    expect(find.textContaining(S.missingPrices), findsOneWidget);
  });

  // 4) A dish without a price: "ціни немає", never "0 грн" or "у межах бюджету".
  testWidgets('4: only an unpriced dish: every sum says "ціни немає", no "0 грн"', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([_entry(14, MealType.lunch, _unpricedRecipeId)]),
      'budget_week_kopecks': 100000,
    });
    await _launch(tester, await _seedOf(tester, unpriced: true));

    // Today: the week row.
    expect(
      find.descendant(of: find.byType(WeekRow), matching: find.textContaining(SCommon.noPrice)),
      findsOneWidget,
    );

    await _openPlanner(tester);
    final week = find.byType(WeekView);
    expect(find.descendant(of: week, matching: find.textContaining(SCommon.noPrice)), findsWidgets);
    expect(find.descendant(of: week, matching: find.text(Money.zero.uahShort)), findsNothing);

    final bars = find.byType(PlanBars);
    expect(find.descendant(of: bars, matching: find.textContaining(SCommon.noPrice)), findsOneWidget);
    expect(find.descendant(of: bars, matching: find.textContaining(SS2.withinBudget)), findsNothing);

    expect(
      find.descendant(of: find.byType(SummaryCard), matching: find.textContaining(SCommon.noPrice)),
      findsWidgets,
    );

    await tester.tap(find.text(S.periodDay));
    await _settle(tester);
    final day = find.byType(DayView);
    expect(find.descendant(of: day, matching: find.textContaining(SCommon.noPrice)), findsOneWidget);
    expect(find.descendant(of: day, matching: find.textContaining(Money.zero.uahShort)), findsNothing);
  });

  testWidgets('4b: unpriced + priced dish: sums start with "від ", bars do not say "у межах бюджету"',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([
        _entry(14, MealType.lunch, _unpricedRecipeId),
        _entry(14, MealType.dinner, 'borscht'),
      ]),
      'budget_week_kopecks': 100000,
    });
    await _launch(tester, await _seedOf(tester, unpriced: true));
    final container = ProviderScope.containerOf(tester.element(find.byType(TodayScreen)));
    final calc = container.read(costCalculatorProvider)!;
    final city = container.read(selectedCityProvider).id;
    final borscht = container.read(seedDataProvider).value!.recipesById['borscht']!;
    final priced = calc.dishCost(borscht, portions: 2, cityId: city).totalUsed.uahShort;

    expect(
      find.descendant(of: find.byType(WeekRow), matching: find.textContaining(SS4.atLeast(''))),
      findsOneWidget,
    );

    await _openPlanner(tester);
    expect(
      find.descendant(of: find.byType(WeekView), matching: find.text(SS4.atLeast(priced))),
      findsWidgets,
    );
    expect(
      find.descendant(of: find.byType(PlanBars), matching: find.textContaining(SS2.withinBudget)),
      findsNothing,
    );
  });

  // 6) The clear-week dialog names the dates of the week.
  testWidgets('6: "Очистити тиждень" dialog shows the week dates', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([_entry(14, MealType.breakfast, 'oatmeal_apple')]),
    });
    await _launch(tester, await _seedOf(tester));
    await _openPlanner(tester);

    await tester.tap(find.byTooltip(SS2.more));
    await _settle(tester);
    await tester.tap(find.text(SS2.clearWeek));
    await _settle(tester);

    expect(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.textContaining('14–18 жовтня'),
      ),
      findsOneWidget,
    );
  });

  testWidgets('6b: "Очистити тиждень" from today keeps the days before today', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([
        _entry(12, MealType.breakfast, 'oatmeal_apple'),
        _entry(14, MealType.breakfast, 'oatmeal_apple'),
      ]),
    });
    await _launch(tester, await _seedOf(tester));
    await _openPlanner(tester);

    await tester.tap(find.byTooltip(SS2.more));
    await _settle(tester);
    await tester.tap(find.text(SS2.clearWeek));
    await _settle(tester);
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text(SS2.clear)));
    await _settle(tester);

    final raw = await tester.runAsync(() async {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString('meal_plan_v1');
    });
    expect(decodePlan(raw).map((e) => e.date.day), [12]);
  });

  // 7) Calorie goal follows the diet goal and the family.
  testWidgets('7: diet goal "lose" lowers the calorie goal to 85%', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([_entry(14, MealType.breakfast, 'oatmeal_apple')]),
      'food_prefs_v1': FoodPreferences(goal: DietGoal.lose).toJson(),
    });
    await _launch(tester, await _seedOf(tester));

    // 2000 * 0.85 = 1700.
    expect(find.textContaining('з ${_grouped(1700)}'), findsOneWidget);
    expect(find.textContaining('з 2\u00A0000'), findsNothing);
  });

  testWidgets('7b: with a family the calorie goal is the auto-plan goal with the diet factor',
      (tester) async {
    final members = [
      FamilyMember.of('a', MemberType.adult, name: 'Олена'),
      FamilyMember.of('c', MemberType.child, name: 'Соломія'),
    ];
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([_entry(14, MealType.breakfast, 'oatmeal_apple')]),
      'food_prefs_v1': FoodPreferences(goal: DietGoal.lose).toJson(),
      'family_v1': encodeFamily(members),
    });
    await _launch(tester, await _seedOf(tester));

    final goal = autoPlanDailyKcal(
      members: members,
      personalGoal: 2000,
      factor: DietGoal.lose.kcalFactor,
    );
    expect(find.textContaining('з ${_grouped(goal)}'), findsOneWidget);
  });

  // 9) Rounding: hero, day header and summary show the sum of the shown rows.
  testWidgets('9: one day with rounding: hero, planner day and summary equal the shown rows',
      (tester) async {
    final seed = await _seedOf(tester);
    final combo = (await tester.runAsync(() => _roundingCombo(seed)))!;
    expect(combo, isNotEmpty, reason: 'не знайдено страв, де округлення дає різницю');

    final meals = [MealType.breakfast, MealType.lunch, MealType.dinner];
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([
        for (var i = 0; i < combo.length; i++)
          PlanEntry(
            date: _today,
            meal: meals[i],
            recipeId: combo[i].id,
            portions: 2,
          ),
      ]),
    });
    await _launch(tester, seed);

    final container = ProviderScope.containerOf(tester.element(find.byType(TodayScreen)));
    final calc = container.read(costCalculatorProvider)!;
    final city = container.read(selectedCityProvider).id;
    var shownSum = 0;
    for (final r in combo) {
      shownSum += calc.dishCost(r, portions: 2, cityId: city).totalUsed.asShown.kopecks;
    }
    final shown = Money(shownSum).uahShort;
    var rawSum = 0;
    for (final r in combo) {
      rawSum += calc.dishCost(r, portions: 2, cityId: city).totalUsed.kopecks;
    }
    final raw = Money(rawSum);
    expect(raw.uahShort, isNot(shown), reason: 'сума сирих цін і сума показаних рядків мають різнитися');

    expect(find.descendant(of: find.byType(TodayHero), matching: find.text(shown)), findsOneWidget);

    await _openPlanner(tester);
    // The planner must not show the rounded total of the exact sum as the day/dishes total.
    expect(
      find.descendant(of: find.byType(WeekView), matching: find.text(raw.uahShort)),
      findsNothing,
      reason: 'тиждень показує округлену суму сирих цін, а не суму рядків',
    );
    expect(
      find.descendant(of: find.byType(SummaryCard), matching: find.textContaining(raw.uahShort)),
      findsNothing,
      reason: 'підсумок показує округлену суму сирих цін, а не суму рядків',
    );
    expect(find.descendant(of: find.byType(WeekView), matching: find.text(shown)), findsWidgets);
    expect(
      find.descendant(of: find.byType(SummaryCard), matching: find.textContaining(shown)),
      findsWidgets,
    );
  });
}
