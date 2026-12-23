import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/own_recipes/domain/recipe_page.dart';
import 'package:my_app/features/own_recipes/domain/recipe_text.dart';
import 'package:my_app/features/own_recipes/presentation/recipe_draft.dart';

OwnRecipe _recipe({List<String> skipped = const []}) => OwnRecipe(
      id: 'own_1',
      title: 'Салат',
      servings: 2,
      minutes: 10,
      lines: const [OwnLine(ingredientId: 'beet', amount: 100, unit: Unit.g)],
      steps: const ['Наріжте.'],
      skipped: skipped,
    );

void main() {
  group('capSkipped', () {
    test('trims, drops empty lines and cuts long ones', () {
      final out = capSkipped(['  сіль  ', '', '   ', 'а' * 300]);
      expect(out, ['сіль', 'а' * maxSkippedLength]);
    });

    test('50 lines stay; more keep 49 and say how many are not shown', () {
      final fifty = [for (var i = 0; i < 50; i++) 'рядок $i'];
      expect(capSkipped(fifty), fifty);
      final out = capSkipped([for (var i = 0; i < 60; i++) 'рядок $i']);
      expect(out.length, maxSkippedLines);
      expect(out.take(49), fifty.take(49));
      expect(out.last, 'Ще 11 рядків не показано');
      expect(capSkipped([for (var i = 0; i < 51; i++) 'x$i']).last, 'Ще 2 рядки не показано');
    });
  });

  group('storage', () {
    test('skipped lines survive the round trip and are written only when there are some', () {
      final back = readOwnRecipes(encodeOwnRecipes([_recipe(skipped: ['арахіс трохи'])]));
      expect(back.recipes.single.skipped, ['арахіс трохи']);
      expect(back.damaged, isFalse);
      final empty = (jsonDecode(encodeOwnRecipes([_recipe()])) as List<dynamic>).single as Map<String, dynamic>;
      expect(empty.containsKey('skipped'), isFalse);
      expect(readOwnRecipes(jsonEncode([empty])).recipes.single.skipped, isEmpty);
    });

    test('a wrong type of the field does not drop the recipe', () {
      final map = (jsonDecode(encodeOwnRecipes([_recipe()])) as List<dynamic>).single as Map<String, dynamic>;
      for (final (raw, expected) in <(Object?, List<String>)>[
        ('сіль', []),
        (5, []),
        ({'a': 'b'}, []),
        (null, []),
        ([1, 'сіль', null], ['сіль']),
      ]) {
        final back = readOwnRecipes(jsonEncode([
          {...map, 'skipped': raw},
        ]));
        expect(back.damaged, isFalse, reason: '$raw');
        expect(back.recipes.single.skipped, expected, reason: '$raw');
      }
    });

    test('copies keep the lines of this recipe; the app recipe says there are unread lines', () {
      final r = _recipe(skipped: ['а']);
      expect(r.withPhoto('a.jpg').skipped, ['а']);
      expect(r.withCreatedAt(DateTime(2026)).skipped, ['а']);
      expect(r.keeping(_recipe(skipped: ['б'])).skipped, ['а']);
      expect(_recipe().keeping(r).skipped, isEmpty);
      expect(r.toRecipe().hasUnreadLines, isTrue);
      expect(_recipe().toRecipe().hasUnreadLines, isFalse);
    });
  });

  group('import', () {
    test('a draft saves its skipped lines, capped', () {
      final draft = RecipeDraft(
        id: 'own_1',
        source: const RecipeSource(SourceKind.text),
        skipped: ['  сіль  ', '', 'а' * 300],
      );
      expect(draft.toOwnRecipe().skipped, ['сіль', 'а' * maxSkippedLength]);
    });

    test('text: ingredient lines over the limit go to skipped as written', () {
      final text = ['Інгредієнти:', for (var i = 1; i <= maxLines + 2; i++) '$i г борошна'].join('\n');
      final r = parseRecipeText(text, const {});
      expect(r.lines.length, maxLines);
      expect(r.skipped, ['41 г борошна', '42 г борошна']);
      final many = ['Інгредієнти:', for (var i = 1; i <= maxLines + 60; i++) '$i г борошна'].join('\n');
      expect(parseRecipeText(many, const {}).skipped.length, maxSkippedLines);
    });

    test('page: ingredient lines over the limit go to skipped as written', () {
      final page = jsonEncode({
        '@type': 'Recipe',
        'name': 'Тест',
        'recipeIngredient': [for (var i = 1; i <= maxLines + 2; i++) '$i г борошна'],
      });
      final r = parseRecipePage(
        '<script type="application/ld+json">$page</script>',
        Uri.parse('https://example.com/r'),
        const {},
      )!;
      expect(r.recipe.lines.length, maxLines);
      expect(r.recipe.skipped, ['41 г борошна', '42 г борошна']);
    });
  });
}
