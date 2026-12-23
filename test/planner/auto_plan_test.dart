import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/auto_plan.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

Recipe _dish(String id, RecipeCategory category) => Recipe(
      id: id,
      title: id,
      servings: 2,
      minutes: 20,
      ingredients: [RecipeIngredient(ingredientId: 'x', quantity: Quantity.of(1, Unit.pcs))],
      steps: const ['cook'],
      categories: [category],
    );

// A pool with 6 breakfasts and 15 home dishes (lunch and dinner).
final _breakfasts = [for (var i = 1; i <= 6; i++) _dish('b$i', RecipeCategory.breakfast)];
final _mains = [for (var i = 1; i <= 10; i++) _dish('m$i', RecipeCategory.home)];
final _all = [..._breakfasts, ..._mains, ..._spares];

// Five more dishes like the first five (same energy and price): enough for the weekly limit of a dish.
final _spares = [for (var i = 11; i <= 15; i++) _dish('m$i', RecipeCategory.home)];

// A cheap side dish whose calories fit a lunch perfectly (840 kcal for two portions).
final _side = _dish('s1', RecipeCategory.sides);
final _side2 = _dish('s2', RecipeCategory.sides);

// Per serving: breakfasts 300-550 kcal, mains 400-850 kcal; the higher the number the dearer.
final _kcal = {
  for (final (i, r) in _breakfasts.indexed) r.id: 300 + i * 50,
  for (final (i, r) in _mains.indexed) r.id: 400 + i * 50,
  for (final (i, r) in _spares.indexed) r.id: 400 + i * 50,
  's1': 420,
  's2': 180,
};
final _cost = {
  for (final (i, r) in _breakfasts.indexed) r.id: Money.uah(10 + i * 4),
  for (final (i, r) in _mains.indexed) r.id: Money.uah(20 + i * 8),
  for (final (i, r) in _spares.indexed) r.id: Money.uah(20 + i * 8),
  's1': Money.uah(5),
  's2': Money.uah(8),
};

final _week = DateRange.week(DateTime.utc(2026, 10, 19)).dates.toList();
const _meals = [MealType.breakfast, MealType.lunch, MealType.dinner];

/// Purchase cost in the tests: every serving of every planned dish.
Money _purchase(List<PlanEntry> entries) =>
    entries.fold(Money.zero, (sum, e) => sum + _cost[e.recipeId]!.times(e.portions));

AutoPlanInput _input({
  List<Recipe>? recipes,
  Money? budget,
  List<PlanEntry> existing = const [],
  int variant = 0,
  int dailyKcal = 2400,
}) =>
    AutoPlanInput(
      days: _week,
      meals: _meals,
      recipes: recipes ?? _all,
      portions: 2,
      dailyKcal: dailyKcal,
      kcalPerServing: (r) => _kcal[r.id],
      dishCostPerServing: (r) => _cost[r.id],
      purchaseCost: _purchase,
      budget: budget,
      existing: existing,
      variant: variant,
    );

void main() {
  group('buildAutoPlan', () {
    test('fills every meal of every day', () {
      final r = buildAutoPlan(_input());
      expect(r.entries.length, 21);
      expect(r.totalSlots, 21);
      expect(r.isComplete, isTrue);
      // Each (day, meal) appears once.
      final keys = {for (final e in r.entries) (e.date, e.meal)};
      expect(keys.length, 21);
    });

    test('breakfasts come from breakfast dishes; lunches and dinners from the others', () {
      final r = buildAutoPlan(_input());
      for (final e in r.entries) {
        if (e.meal == MealType.breakfast) {
          expect(e.recipeId, startsWith('b'));
        } else {
          expect(e.recipeId, startsWith('m'));
        }
      }
    });

    test('a side dish is not served as a lunch or dinner while real dishes exist', () {
      final r = buildAutoPlan(_input(recipes: [..._all, _side]));
      expect(r.entries.where((e) => e.recipeId == 's1'), isEmpty);
    });

    test('lunch and dinner need protein; breakfast does not', () {
      // m1 is the cheapest main and fits well, but has no protein.
      final r = buildAutoPlan(AutoPlanInput(
        days: _week,
        meals: _meals,
        recipes: _all,
        portions: 2,
        dailyKcal: 2400,
        kcalPerServing: (x) => _kcal[x.id],
        dishCostPerServing: (x) => _cost[x.id],
        purchaseCost: _purchase,
        hasProtein: (x) => x.id != 'm1' && x.id != 'b1',
      ));
      final lunchDinner = r.entries.where((e) => e.meal != MealType.breakfast);
      expect(lunchDinner.where((e) => e.recipeId == 'm1'), isEmpty);
      // Breakfasts ignore the rule.
      expect(r.entries.where((e) => e.recipeId == 'b1'), isNotEmpty);
    });

    test('when no dish has protein, the plan still fills every meal', () {
      final r = buildAutoPlan(AutoPlanInput(
        days: _week,
        meals: _meals,
        recipes: _all,
        portions: 2,
        dailyKcal: 2400,
        kcalPerServing: (x) => _kcal[x.id],
        dishCostPerServing: (x) => _cost[x.id],
        purchaseCost: _purchase,
        hasProtein: (_) => false,
      ));
      expect(r.isComplete, isTrue);
    });

    test('the same main protein is not served on consecutive days when others exist', () {
      // Half of the mains are "sausages", the rest are "chicken"; sausages are the cheapest and fit best.
      String? protein(Recipe r) => r.id.startsWith('m') ? (int.parse(r.id.substring(1)) <= 5 ? 'sausages' : 'chicken') : null;
      final r = buildAutoPlan(AutoPlanInput(
        days: _week,
        meals: const [MealType.lunch],
        recipes: _mains,
        portions: 2,
        dailyKcal: 2400,
        kcalPerServing: (x) => _kcal[x.id],
        dishCostPerServing: (x) => _cost[x.id],
        purchaseCost: _purchase,
        mainProtein: protein,
      ));
      final byDay = {for (final e in r.entries) _week.indexOf(e.date): protein(_mains.firstWhere((m) => m.id == e.recipeId))};
      var sameInARow = 0;
      for (var d = 1; d < 7; d++) {
        if (byDay[d] == byDay[d - 1]) sameInARow++;
      }
      expect(sameInARow, lessThan(3), reason: byDay.toString());
    });

    test('a main dish that needs a side gets one in the same meal; others do not', () {
      // m1..m4 are meat alone; m5.. are complete. Two side dishes are available.
      bool needsSide(Recipe r) => r.id.startsWith('m') && int.parse(r.id.substring(1)) <= 4;
      final r = buildAutoPlan(AutoPlanInput(
        days: _week,
        meals: _meals,
        recipes: [..._all, _side, _side2],
        portions: 2,
        dailyKcal: 2400,
        kcalPerServing: (x) => _kcal[x.id],
        dishCostPerServing: (x) => _cost[x.id],
        purchaseCost: _purchase,
        needsSide: needsSide,
      ));
      final sides = r.entries.where((e) => e.recipeId.startsWith('s')).toList();
      final mainsNeeding = r.entries.where((e) => e.recipeId.startsWith('m') && needsSide(_all.firstWhere((m) => m.id == e.recipeId)));
      // One side per main that needs it, in the same slot, never at breakfast.
      expect(sides.length, mainsNeeding.length);
      expect(sides, isNotEmpty);
      for (final side in sides) {
        expect(side.meal, isNot(MealType.breakfast));
        expect(mainsNeeding.any((m) => m.date == side.date && m.meal == side.meal), isTrue);
      }
      // A meal is still one slot: the plan is complete and counts slots, not dishes.
      expect(r.isComplete, isTrue);
      expect(r.filledSlots, 21);
      expect(r.entries.length, 21 + sides.length);
    });

    test('without side dishes in the pool, nothing is paired and nothing breaks', () {
      final r = buildAutoPlan(AutoPlanInput(
        days: _week,
        meals: _meals,
        recipes: _all,
        portions: 2,
        dailyKcal: 2400,
        kcalPerServing: (x) => _kcal[x.id],
        dishCostPerServing: (x) => _cost[x.id],
        purchaseCost: _purchase,
        needsSide: (_) => true,
      ));
      expect(r.entries.length, 21);
      expect(r.isComplete, isTrue);
    });

    test('a dish is not repeated within three days in the same meal pool', () {
      final r = buildAutoPlan(_input());
      final byDay = <int, Set<String>>{};
      for (final e in r.entries) {
        byDay.putIfAbsent(_week.indexOf(e.date), () => {}).add(e.recipeId);
      }
      for (var d = 0; d < 6; d++) {
        for (var gap = 1; gap < 3; gap++) {
          if (d + gap > 6) continue;
          expect(byDay[d]!.intersection(byDay[d + gap]!), isEmpty, reason: 'day $d and ${d + gap}');
        }
      }
    });

    test('calories stay near the goal', () {
      final r = buildAutoPlan(_input(dailyKcal: 2400));
      // Two portions each: a day is about 2 x (breakfast + lunch + dinner servings).
      expect(r.avgKcalPerDay, inInclusiveRange(2400 * 0.75, 2400 * 1.25));
    });

    test('existing dishes are kept and their slots are not filled again', () {
      final existing = [
        PlanEntry(date: _week[0], meal: MealType.breakfast, recipeId: 'b1', portions: 2),
        PlanEntry(date: _week[2], meal: MealType.dinner, recipeId: 'm3', portions: 2),
      ];
      final r = buildAutoPlan(_input(existing: existing));
      expect(r.entries.length, 19);
      expect(r.totalSlots, 19);
      for (final e in r.entries) {
        expect(
          (e.date == _week[0] && e.meal == MealType.breakfast) ||
              (e.date == _week[2] && e.meal == MealType.dinner),
          isFalse,
        );
      }
      // The price covers the dishes that were already there.
      expect(r.purchaseTotal.kopecks, greaterThan(_purchase(r.entries).kopecks));
    });

    test('a budget that can be met is met', () {
      final free = buildAutoPlan(_input());
      // Without packs the plan is found by plain descent; under the weekly dish limits it reaches
      // about 88% of the free week. The search over packs is measured in auto_plan_quality_test.
      final budget = Money(free.purchaseTotal.kopecks * 90 ~/ 100);
      final r = buildAutoPlan(_input(budget: budget));
      expect(r.purchaseTotal.kopecks, lessThanOrEqualTo(budget.kopecks));
      expect(r.overBudget, isNull);
      expect(r.isComplete, isTrue);
    });

    test('a budget that cannot be met gives the closest plan and the excess', () {
      final r = buildAutoPlan(_input(budget: const Money.uah(50)));
      expect(r.isComplete, isTrue);
      expect(r.overBudget, isNotNull);
      expect(r.overBudget!.kopecks, greaterThan(0));
      // The plan is cheaper than a plan made without a budget.
      expect(r.purchaseTotal.kopecks, lessThan(buildAutoPlan(_input()).purchaseTotal.kopecks));
    });

    test('a roomy budget changes nothing', () {
      final free = buildAutoPlan(_input());
      final r = buildAutoPlan(_input(budget: const Money.uah(100000)));
      expect(r.purchaseTotal, free.purchaseTotal);
      expect(r.overBudget, isNull);
    });

    test('the same variant gives the same plan, another variant another one', () {
      List<String> ids(AutoPlanResult r) => [for (final e in r.entries) e.recipeId];
      final a = ids(buildAutoPlan(_input(variant: 1)));
      final b = ids(buildAutoPlan(_input(variant: 1)));
      final c = ids(buildAutoPlan(_input(variant: 2)));
      expect(a, b);
      expect(a, isNot(c));
    });

    test('no dishes gives no entries and no crash', () {
      final r = buildAutoPlan(_input(recipes: const []));
      expect(r.entries, isEmpty);
      expect(r.filledSlots, 0);
      expect(r.isComplete, isFalse);
    });

    test('without breakfast dishes every meal still gets something', () {
      final r = buildAutoPlan(_input(recipes: _mains));
      expect(r.isComplete, isTrue);
    });

    test('dishes without a known cost or energy do not break the plan', () {
      final r = buildAutoPlan(AutoPlanInput(
        days: _week,
        meals: _meals,
        recipes: _all,
        portions: 2,
        dailyKcal: 2400,
        kcalPerServing: (_) => null,
        dishCostPerServing: (_) => null,
        purchaseCost: (_) => Money.zero,
      ));
      expect(r.isComplete, isTrue);
    });
  });
}
