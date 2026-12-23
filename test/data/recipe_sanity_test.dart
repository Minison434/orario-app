import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/nutrition/domain/nutrition_calculator.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

String _read(String name) => File('assets/seed/$name').readAsStringSync();

/// Sanity checks of recipe quantities: grams and kcal per serving by category.
/// Set RECIPE_REPORT=1 to print every recipe (for review), otherwise only asserts.
void main() {
  final ingredients = parseIngredients(_read('ingredients.json'));
  final recipes = parseRecipes(_read('recipes.json'));
  final nutrition = NutritionCalculator(ingredients: ingredients);

  /// Edible grams per serving (volume through density, pieces through piece mass).
  double gramsPerServing(Recipe r) {
    var mg = 0.0;
    for (final line in r.ingredients) {
      final ing = ingredients[line.ingredientId]!;
      final q = scaledQuantity(line, r, r.servings);
      switch (q.dimension) {
        case Dimension.mass:
          mg += q.milli;
        case Dimension.volume:
          mg += q.milli * (ing.gramsPerLiter ?? 1000) / 1000;
        case Dimension.count:
          mg += q.milli * (ing.gramsPerPiece ?? 0);
      }
    }
    return mg / 1000 / r.servings;
  }

  group('recipe sanity', () {
    test('every recipe has complete energy data', () {
      for (final r in recipes) {
        final n = nutrition.recipe(r, portions: r.servings);
        expect(n.missingIngredientIds, isEmpty, reason: r.id);
      }
    });

    test('grams, kcal, servings and time per recipe stay in a believable range', () {
      // Wide bounds on purpose: they catch typos (2000 g instead of 200 g), not taste.
      for (final r in recipes) {
        final n = nutrition.recipe(r, portions: r.servings);
        final g = gramsPerServing(r);
        expect(r.servings, inInclusiveRange(1, 12), reason: r.id);
        expect(r.minutes, inInclusiveRange(3, 300), reason: r.id);
        expect(g, inInclusiveRange(40, 800), reason: '${r.id}: ${g.round()} g per serving');
        expect(n.perServingKcal, inInclusiveRange(20, 1200),
            reason: '${r.id}: ${n.perServingKcal} kcal per serving');
      }
    });

    test('report', () {
      if (Platform.environment['RECIPE_REPORT'] != '1') return;
      final rows = <String>[];
      for (final r in recipes) {
        final n = nutrition.recipe(r, portions: r.servings);
        rows.add('${r.id}|${r.categories.map((c) => c.name).join('+')}|s${r.servings}|'
            '${gramsPerServing(r).round()}g|${n.perServingKcal}kcal|${r.minutes}min');
      }
      File('build/recipe_sanity.txt').writeAsStringSync(rows.join('\n'));
    });
  });
}
