import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/auto_plan.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

Recipe _dish(String id, RecipeCategory category, String product) => Recipe(
      id: id,
      title: id,
      servings: 2,
      minutes: 20,
      ingredients: [RecipeIngredient(ingredientId: product, quantity: Quantity.of(1, Unit.pcs))],
      steps: const ['cook'],
      categories: [category],
    );

final _breakfasts = [for (var i = 1; i <= 6; i++) _dish('b$i', RecipeCategory.breakfast, 'b$i')];

// The first eight mains are the cheap ones and all made with rice.
final _mains = [for (var i = 1; i <= 16; i++) _dish('m$i', RecipeCategory.home, i <= 8 ? 'rice' : 'm$i')];

final _week = DateRange.week(DateTime.utc(2026, 10, 19)).dates.toList();

/// Every product of a dish is bought in packs of two servings.
List<PackNeed> _packs(PlanEntry e) {
  final recipe = [..._breakfasts, ..._mains].firstWhere((r) => r.id == e.recipeId);
  final product = recipe.ingredients.single.ingredientId;
  final number = int.parse(recipe.id.substring(1));
  return [
    PackNeed(key: product, milli: 1000, packMilli: 2000, minPacks: 1, packKopecks: 1000 + number * 500),
  ];
}

Money _purchase(List<PlanEntry> entries) {
  final milli = <String, int>{};
  final packs = <String, PackNeed>{};
  for (final e in entries) {
    for (final n in _packs(e)) {
      milli[n.key] = (milli[n.key] ?? 0) + n.milli;
      packs[n.key] = n;
    }
  }
  var total = 0;
  for (final MapEntry(:key, :value) in milli.entries) {
    total += ((value + packs[key]!.packMilli - 1) ~/ packs[key]!.packMilli) * packs[key]!.packKopecks;
  }
  return Money(total);
}

AutoPlanInput _input({
  Money? budget,
  List<Recipe>? recipes,
  List<PlanEntry> existing = const [],
  int variant = 0,
  Money Function(List<PlanEntry>) purchaseCost = _purchase,
  bool packNeeds = true,
}) =>
    AutoPlanInput(
      days: _week,
      meals: const [MealType.breakfast, MealType.lunch, MealType.dinner],
      recipes: recipes ?? [..._breakfasts, ..._mains],
      portions: 2,
      dailyKcal: 2400,
      kcalPerServing: (r) => r.id.startsWith('b') ? 350 : 450,
      dishCostPerServing: (r) => const Money(1000),
      purchaseCost: purchaseCost,
      packNeeds: packNeeds ? _packs : null,
      budget: budget,
      existing: existing,
      variant: variant,
    );

int _count(Iterable<PlanEntry> entries, bool Function(PlanEntry) test) => entries.where(test).length;

void main() {
  // An impossible budget: the search for a cheaper plan runs.
  const tight = Money(100);

  final rice = {for (final m in _mains.take(8)) m.id};
  int riceDishes(Iterable<PlanEntry> entries) => _count(entries, (e) => rice.contains(e.recipeId));

  /// No dish more than [maxPerDish] times, never twice within three days.
  void expectDishLimits(List<PlanEntry> all, int maxPerDish) {
    for (final e in all) {
      expect(_count(all, (o) => o.recipeId == e.recipeId), lessThanOrEqualTo(maxPerDish), reason: e.recipeId);
      expect(
        _count(all, (o) => o.recipeId == e.recipeId && o.date.difference(e.date).inDays.abs() < 3),
        1,
        reason: e.recipeId,
      );
    }
  }

  group('weekly limits', () {
    // Without a budget and within it the strict limits hold, over it the soft ones.
    const roomy = Money(1000000);
    for (final (name, budget, maxPerDish, maxRice) in [
      ('without a budget', null, 2, 5),
      ('within the budget', roomy, 2, 5),
      ('over the budget', tight, 3, 8),
    ]) {
      test('a dish at most $maxPerDish times, existing entries counted, $name', () {
        final existing = [
          PlanEntry(date: _week[0], meal: MealType.lunch, recipeId: 'm1', portions: 2),
          PlanEntry(date: _week[3], meal: MealType.lunch, recipeId: 'm1', portions: 2),
        ];
        final r = buildAutoPlan(_input(budget: budget, existing: existing));
        expect(r.filledSlots, 19);
        expect(_count(r.entries, (e) => e.recipeId == 'm1'), lessThanOrEqualTo(maxPerDish - 2));
        expectDishLimits([...existing, ...r.entries], maxPerDish);
      });

      test('one starch in at most $maxRice dishes, $name', () {
        final r = buildAutoPlan(_input(budget: budget));
        expect(riceDishes(r.entries), lessThanOrEqualTo(maxRice));
      });
    }

    test('over the budget the limits loosen when that saves money', () {
      final r = buildAutoPlan(_input(budget: tight));
      expect(riceDishes(r.entries), greaterThan(5));
    });

    test('over the budget the strict plan stays when loosening saves nothing', () {
      final r = buildAutoPlan(_input(budget: tight, purchaseCost: (_) => const Money(1000), packNeeds: false));
      expect(riceDishes(r.entries), lessThanOrEqualTo(5));
      expectDishLimits(r.entries, 2);
    });

    test('a pool too small for the limits still fills every meal', () {
      final r = buildAutoPlan(_input(budget: tight, recipes: [..._breakfasts.take(1), ..._mains.take(2)]));
      expect(r.filledSlots, 21);
      expect(r.overBudget, isNotNull);
    });

    test('the same variant gives the same plan', () {
      List<String> ids() => [for (final e in buildAutoPlan(_input(budget: tight, variant: 2)).entries) e.recipeId];
      expect(ids(), ids());
    });
  });
}
