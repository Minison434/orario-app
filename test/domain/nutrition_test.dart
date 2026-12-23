import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/nutrition/domain/nutrition_calculator.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

Recipe recipe(String id, int servings, List<(String, num, Unit)> lines) => Recipe(
      id: id,
      title: id,
      servings: servings,
      minutes: 10,
      ingredients: [
        for (final l in lines)
          RecipeIngredient(ingredientId: l.$1, quantity: Quantity.of(l.$2, l.$3)),
      ],
      steps: const ['s'],
    );

const potato = Ingredient(id: 'potato', name: 'Картопля', aisle: Aisle.produce, kcalPer100g: 77);
const egg = Ingredient(
  id: 'egg', name: 'Яйця', aisle: Aisle.dairy, kcalPer100g: 143, gramsPerPiece: 55);
const oil = Ingredient(
  id: 'oil', name: 'Олія', aisle: Aisle.grocery, gramsPerLiter: 920, kcalPer100g: 884);
const noData = Ingredient(id: 'mystery', name: '?', aisle: Aisle.other);
const eggNoWeight = Ingredient(id: 'quail', name: 'Перепелині', aisle: Aisle.dairy, kcalPer100g: 158);
const liquidNoDensity = Ingredient(id: 'broth', name: 'Бульйон', aisle: Aisle.grocery, kcalPer100g: 10);

final calc = NutritionCalculator(ingredients: {
  for (final i in [potato, egg, oil, noData, eggNoWeight, liquidNoDensity]) i.id: i,
});

DateTime d(int day) => DateTime.utc(2026, 10, day);

void main() {
  group('recipe energy', () {
    test('mass: 300 g of potato for 3 servings', () {
      final n = calc.recipe(recipe('r', 3, [('potato', 300, Unit.g)]), portions: 3);
      expect(n.totalKcal, 231);
      expect(n.perServingKcal, 77);
      expect(n.isComplete, isTrue);
    });

    test('pieces use the piece mass: 2 eggs = 110 g', () {
      final n = calc.recipe(recipe('r', 2, [('egg', 2, Unit.pcs)]), portions: 2);
      expect(n.totalKcal, 157); // 110 g * 1.43 = 157.3
      expect(n.perServingKcal, 79);
    });

    test('volume uses density: 2 tablespoons of oil = 30 ml = 27.6 g', () {
      final n = calc.recipe(recipe('r', 1, [('oil', 2, Unit.tbsp)]), portions: 1);
      expect(n.totalKcal, 244); // 27.6 g * 8.84 = 243.98
    });

    test('portions scale the energy, per serving stays the same', () {
      final r = recipe('r', 4, [('potato', 400, Unit.g), ('egg', 2, Unit.pcs)]);
      final full = calc.recipe(r, portions: 4);
      final half = calc.recipe(r, portions: 2);
      expect(half.totalKcal * 2, closeTo(full.totalKcal, 1));
      expect(half.perServingKcal, full.perServingKcal);
    });

    test('lines are summed', () {
      final n = calc.recipe(
        recipe('r', 1, [('potato', 100, Unit.g), ('egg', 1, Unit.pcs), ('oil', 10, Unit.ml)]),
        portions: 1,
      );
      // 77 + 78.65 (55 g of egg) + 81.3 (10 ml = 9.2 g of oil) = 237
      expect(n.totalKcal, 237);
    });

    test('missing data is reported and totals are lower bounds', () {
      final r = recipe('r', 1, [
        ('potato', 100, Unit.g),
        ('mystery', 100, Unit.g), // no energy value
        ('quail', 3, Unit.pcs), // pieces without a piece mass
        ('broth', 200, Unit.ml), // volume without density
        ('nothing', 1, Unit.g), // unknown ingredient
      ]);
      final n = calc.recipe(r, portions: 1);
      expect(n.totalKcal, 77);
      expect(n.isComplete, isFalse);
      expect(n.missingIngredientIds, {'mystery', 'quail', 'broth', 'nothing'});
    });
  });

  group('period energy', () {
    final recipes = {
      'a': recipe('a', 2, [('potato', 400, Unit.g)]), // 308 kcal total for 2
      'b': recipe('b', 1, [('egg', 2, Unit.pcs)]), // 157 kcal
    };
    final plan = MealPlan([
      PlanEntry(date: d(12), meal: MealType.lunch, recipeId: 'a', portions: 2),
      PlanEntry(date: d(12), meal: MealType.dinner, recipeId: 'b', portions: 1),
      PlanEntry(date: d(14), meal: MealType.dinner, recipeId: 'a', portions: 1),
      PlanEntry(date: d(20), meal: MealType.dinner, recipeId: 'a', portions: 2),
    ]);

    test('by day, total and average over days with dishes', () {
      final p = calc.period(plan: plan, range: DateRange.week(d(14)), recipes: recipes);
      expect(p.kcalByDay.length, 7);
      expect(p.kcalByDay[d(12)], 308 + 157);
      expect(p.kcalByDay[d(14)], 154);
      expect(p.kcalByDay[d(13)], 0);
      expect(p.totalKcal, 308 + 157 + 154);
      expect(p.daysWithDishes, 2);
      expect(p.averagePerPlannedDay, ((308 + 157 + 154) / 2).round());
      expect(p.hasMissingData, isFalse);
    });

    test('a single day and entries outside the range', () {
      final p = calc.period(plan: plan, range: DateRange.day(d(12)), recipes: recipes);
      expect(p.totalKcal, 465);
      final empty = calc.period(plan: plan, range: DateRange.day(d(13)), recipes: recipes);
      expect(empty.totalKcal, 0);
      expect(empty.averagePerPlannedDay, 0);
    });

    test('unknown recipes are skipped, missing data is flagged', () {
      final p = calc.period(
        plan: MealPlan([
          PlanEntry(date: d(12), meal: MealType.lunch, recipeId: 'gone', portions: 1),
          PlanEntry(date: d(12), meal: MealType.lunch, recipeId: 'm', portions: 1),
        ]),
        range: DateRange.day(d(12)),
        recipes: {'m': recipe('m', 1, [('mystery', 50, Unit.g)])},
      );
      expect(p.totalKcal, 0);
      expect(p.hasMissingData, isTrue);
    });
  });

  group('seed energy data', () {
    final ingredients = parseIngredients(File('assets/seed/ingredients.json').readAsStringSync());
    final recipes = parseRecipes(File('assets/seed/recipes.json').readAsStringSync());
    final c = NutritionCalculator(ingredients: ingredients);

    test('every ingredient has an energy value', () {
      for (final i in ingredients.values) {
        expect(i.kcalPer100g, isNotNull, reason: i.id);
        expect(i.kcalPer100g!, inInclusiveRange(0, 900), reason: i.id);
      }
    });

    test('every recipe can be calculated completely', () {
      for (final r in recipes) {
        final n = c.recipe(r, portions: r.servings);
        expect(n.isComplete, isTrue, reason: '${r.id} missing ${n.missingIngredientIds}');
      }
    });

    // 20 kcal is the floor: lightly salted pickles are almost all water.
    test('energy per serving is plausible for a dish (20 to 1500 kcal)', () {
      for (final r in recipes) {
        final n = c.recipe(r, portions: r.servings);
        expect(n.perServingKcal, inInclusiveRange(20, 1500), reason: '${r.title}: ${n.perServingKcal}');
      }
    });

    test('borscht is about 376 kcal per serving', () {
      final borscht = recipes.firstWhere((r) => r.id == 'borscht');
      final n = c.recipe(borscht, portions: 4);
      expect(n.perServingKcal, inInclusiveRange(350, 400));
    });

    test('count ingredients have a piece mass', () {
      for (final r in recipes) {
        for (final line in r.ingredients) {
          if (line.quantity.dimension == Dimension.count) {
            expect(ingredients[line.ingredientId]!.gramsPerPiece, isNotNull,
                reason: line.ingredientId);
          }
        }
      }
    });
  });
}
