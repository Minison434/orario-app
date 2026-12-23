// Pictures of the recipe page (S4) and of the "add to plan" sheet.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s4.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/presentation/recipe_detail_screen.dart';

import 'shot_kit.dart';

/// An own recipe without a photo, with a product of one's own and gluten.
final Map<String, Object> _ownPrefs = {
  'own_recipes_v1': encodeOwnRecipes(const [
    OwnRecipe(
      id: 'own_1',
      title: 'Бабусині налисники з домашнім соусом',
      servings: 4,
      minutes: 45,
      lines: [
        OwnLine(ingredientId: 'flour', amount: 250, unit: Unit.g),
        OwnLine(ingredientId: 'milk', amount: 500, unit: Unit.ml),
        OwnLine(ingredientId: 'own_p_1', amount: 100, unit: Unit.g),
      ],
      customs: {'own_p_1': 'Мій соус'},
      steps: ['Замісіть тісто.', 'Спечіть налисники та подайте із соусом.'],
    ),
  ]),
  'food_prefs_v1': '{"allergens":["gluten"]}',
};

/// Brings [finder] to [alignment] of the page and settles.
Future<void> _show(WidgetTester tester, Finder finder, {double alignment = 0.5}) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: alignment);
  await settleShot(tester);
}

Future<void> _openNutrition(WidgetTester tester) async {
  final row = find.byKey(const ValueKey('nutrition_details'));
  await _show(tester, row);
  await tester.tap(row);
  await settleShot(tester);
}

void main() {
  screenShot('s4_recipe', route: '/recipes/borscht');

  screenShot('s4_recipe_open', route: '/recipes/borscht', prepare: (tester, _) async {
    final price = find.byKey(const ValueKey('price_details'));
    await _show(tester, price);
    await tester.tap(price);
    await settleShot(tester);
    await _openNutrition(tester);
    await _show(tester, price, alignment: 0.2);
  });

  screenShot('s4_recipe_steps', route: '/recipes/borscht', prepare: (tester, _) async {
    await _show(tester, find.text(S.steps), alignment: 0.15);
  });

  screenShot('s4_recipe_end', route: '/recipes/borscht', prepare: (tester, _) async {
    await tester.ensureVisible(find.text(S.yourRating));
    await settleShot(tester);
  });

  screenShot('s4_own', route: '/recipes/own_1', prefs: _ownPrefs);

  screenShot('s4_noprice',
      route: '/recipes/borscht', overrides: [priceBookProvider.overrideWithValue(const PriceBook([]))]);

  screenShot('s4_partial', route: '/recipes/own_1', prefs: _ownPrefs, prepare: (tester, _) async {
    await _openNutrition(tester);
    await _show(tester, find.byKey(const ValueKey('nutrition_details')), alignment: 0.2);
  });

  screenShot('s4_gone', route: '/recipes/nope');

  // Not through the app: its first screen would wait for the same seed.
  screenShot('s4_loading',
      home: () => const RecipeDetailScreen(recipeId: 'borscht'),
      overrides: [seedDataProvider.overrideWith((ref) => Completer<SeedData>().future)]);

  screenShot('s4_sheet', route: '/recipes/borscht', prepare: (tester, _) async {
    await tester.tap(find.text(SS4.toPlan));
    await settleShot(tester);
  });

  screenShot('s4_large', route: '/recipes/borscht', textScale: 1.3);
}
