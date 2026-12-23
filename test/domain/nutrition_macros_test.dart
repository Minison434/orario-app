import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/nutrition/domain/nutrition_calculator.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

Recipe _recipe(String id, int servings, List<(String, num, Unit)> lines) => Recipe(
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

// Macros per 100 g are arbitrary test values, not USDA data.
const potato = Ingredient(
  id: 'potato',
  name: 'Картопля',
  aisle: Aisle.produce,
  kcalPer100g: 77,
  proteinPer100g: 2.1,
  fatPer100g: 0.1,
  carbsPer100g: 17.5,
);
const bread = Ingredient(
  id: 'bread',
  name: 'Хліб',
  aisle: Aisle.bakery,
  kcalPer100g: 265,
  proteinPer100g: 9,
  fatPer100g: 3.2,
  carbsPer100g: 49,
);
const noMacros = Ingredient(id: 'mystery', name: 'Без БЖУ', aisle: Aisle.other, kcalPer100g: 100);
const quail = Ingredient(
  id: 'quail',
  name: 'Перепелині',
  aisle: Aisle.dairy,
  kcalPer100g: 158,
  proteinPer100g: 13,
  fatPer100g: 11,
  carbsPer100g: 0.6,
);

void main() {
  // servings 2: a line of 400 g is 200 g for one portion.
  final dish = _recipe('dish', 2, [('potato', 400, Unit.g), ('bread', 100, Unit.g)]);
  final calc = NutritionCalculator(ingredients: const {'potato': potato, 'bread': bread});

  test('macros for one portion; total scales with portions, per serving stays', () {
    final one = calc.recipe(dish, portions: 1);
    final two = calc.recipe(dish, portions: 2);

    expect(one.totalGrams, 250);
    expect(one.totalMacros!.protein, closeTo(8.7, 1e-9));
    expect(one.totalMacros!.fat, closeTo(1.8, 1e-9));
    expect(one.totalMacros!.carbs, closeTo(59.5, 1e-9));
    expect(one.perServingMacros!.protein, closeTo(8.7, 1e-9));
    expect(one.hasCompleteMacros, isTrue);
    expect(one.missingMacroIds, isEmpty);

    expect(two.totalGrams, 500);
    expect(two.totalMacros!.protein, closeTo(17.4, 1e-9));
    expect(two.totalMacros!.carbs, closeTo(2 * one.totalMacros!.carbs, 1e-9));
    expect(two.perServingMacros!.protein, closeTo(one.perServingMacros!.protein, 1e-9));
    expect(two.perServingMacros!.carbs, closeTo(one.perServingMacros!.carbs, 1e-9));
  });

  test('per 100 g is total divided by total mass, independent of portions', () {
    final one = calc.recipe(dish, portions: 1);
    final two = calc.recipe(dish, portions: 2);

    // 8.7 g protein in 250 g of raw mix.
    expect(one.per100gMacros!.protein, closeTo(8.7 / 250 * 100, 1e-9));
    expect(two.per100gMacros!.protein, closeTo(one.per100gMacros!.protein, 1e-9));
    expect(two.per100gMacros!.fat, closeTo(one.per100gMacros!.fat, 1e-9));
    expect(two.per100gMacros!.carbs, closeTo(one.per100gMacros!.carbs, 1e-9));

    // 286.5 kcal in 250 g is 114.6 kcal per 100 g, rounded to 115.
    expect(one.per100gKcal, 115);
    expect(two.per100gKcal, 115);
  });

  test('a product without macro data is listed, not counted as zero silently', () {
    final calc2 = NutritionCalculator(
      ingredients: const {'potato': potato, 'mystery': noMacros},
    );
    final r = calc2.recipe(
      _recipe('mixed', 1, [('potato', 200, Unit.g), ('mystery', 100, Unit.g)]),
      portions: 1,
    );

    expect(r.hasCompleteMacros, isFalse);
    expect(r.missingMacroIds, {'mystery'});
    expect(r.totalMacros!.protein, closeTo(4.2, 1e-9));
    expect(r.totalGrams, 300);
    expect(r.isComplete, isTrue);
  });

  test('a recipe where no line has macros gives null macros', () {
    final calc2 = NutritionCalculator(ingredients: const {'mystery': noMacros});
    final r = calc2.recipe(_recipe('none', 1, [('mystery', 100, Unit.g)]), portions: 1);

    expect(r.totalMacros, isNull);
    expect(r.perServingMacros, isNull);
    expect(r.per100gMacros, isNull);
    expect(r.hasCompleteMacros, isFalse);
    expect(r.missingMacroIds, {'mystery'});
    expect(r.totalGrams, 100);
    expect(r.totalKcal, 100);
  });

  test('unknown mass gives null totalGrams and per100g, macros of known lines stay', () {
    // Quail eggs are counted in pieces but have no piece weight.
    final calc2 = NutritionCalculator(ingredients: const {'potato': potato, 'quail': quail});
    final r = calc2.recipe(
      _recipe('unknown', 1, [('potato', 200, Unit.g), ('quail', 2, Unit.pcs)]),
      portions: 1,
    );

    expect(r.totalGrams, isNull);
    expect(r.per100gKcal, isNull);
    expect(r.per100gMacros, isNull);
    expect(r.totalMacros!.protein, closeTo(4.2, 1e-9));
    expect(r.perServingMacros!.protein, closeTo(4.2, 1e-9));
    expect(r.missingMacroIds, {'quail'});
    expect(r.hasCompleteMacros, isFalse);
  });

  test('a recipe with no lines has no mass and no macros', () {
    final r = calc.recipe(_recipe('empty', 1, const []), portions: 1);

    expect(r.totalGrams, isNull);
    expect(r.per100gKcal, isNull);
    expect(r.totalMacros, isNull);
    expect(r.per100gMacros, isNull);
    expect(r.hasCompleteMacros, isFalse);
  });
}
