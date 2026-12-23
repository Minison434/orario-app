// Pictures of the unread lines of a pasted recipe (R2): the preview, the own-recipe form and the recipe card.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s7.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/preferences/presentation/dish_warnings.dart';

import 'shot_kit.dart';

const _text = '''
Горіхові млинці

Інгредієнти:
- 300 г борошна
- 500 мл молока
жменя горіхів
- 2 яйця
Сіль та чорний мелений перець за смаком
- 100 г топінамбура
- 1 ст. л. цукру

Приготування:
1. Змішайте борошно з молоком і яйцями.
2. Смажте по 2 хвилини з кожного боку.
''';

final _textRoute = Uri(path: '/add-recipe', queryParameters: {'text': _text}).toString();

/// An own recipe with two unread lines left over from the paste, and flour (gluten).
final Map<String, Object> _ownPrefs = {
  'own_recipes_v1': encodeOwnRecipes(const [
    OwnRecipe(
      id: 'own_r2',
      title: 'Горіхові млинці',
      servings: 4,
      minutes: 30,
      lines: [
        OwnLine(ingredientId: 'flour', amount: 300, unit: Unit.g),
        OwnLine(ingredientId: 'milk', amount: 500, unit: Unit.ml),
      ],
      steps: ['Змішайте борошно з молоком і яйцями.', 'Смажте по 2 хвилини з кожного боку.'],
      skipped: ['1 cup peanuts', 'жменя горіхів'],
    ),
  ]),
};

/// Same recipe, with a food preference that avoids gluten.
final Map<String, Object> _cardPrefs = {
  ..._ownPrefs,
  'food_prefs_v1': '{"allergens":["gluten"]}',
};

Future<void> _show(WidgetTester tester, Finder finder, {double alignment = 0.5}) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: alignment);
  await settleShot(tester);
}

void main() {
  screenShot('r2_preview', route: _textRoute, prepare: (tester, _) async {
    await tester.tap(find.text(SS7.parse));
    await settleShot(tester);
  });

  screenShot('r2_preview_bottom', route: _textRoute, prepare: (tester, _) async {
    await tester.tap(find.text(SS7.parse));
    await settleShot(tester);
    await _show(tester, find.text(SS7.skippedTitle), alignment: 0.2);
  });

  screenShot('r2_form', route: '/own-recipe/own_r2', prefs: _ownPrefs, prepare: (tester, _) async {
    await _show(tester, find.text(SS7.skippedTitle), alignment: 0.2);
  });

  screenShot('r2_card', route: '/recipes/own_r2', prefs: _cardPrefs, prepare: (tester, _) async {
    await _show(tester, find.byType(DishWarnings), alignment: 0.4);
  });
}
