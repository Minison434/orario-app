import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/domain/storage.dart';

void main() {
  test('days are written in Ukrainian plural forms', () {
    expect(daysText(1), '1 день');
    expect(daysText(3), '3 дні');
    expect(daysText(5), '5 днів');
    expect(daysText(11), '11 днів');
    expect(daysText(21), '21 день');
  });

  test('after "до" the genitive is used', () {
    expect(upToDaysText(1), '1 дня');
    expect(upToDaysText(3), '3 днів');
    expect(upToDaysText(5), '5 днів');
    expect(upToDaysText(21), '21 дня');
    expect(upToDaysText(11), '11 днів');
  });

  test('freezer time is given in months', () {
    expect(monthsText(30), '1 міс.');
    expect(monthsText(60), '2 міс.');
    expect(monthsText(90), '3 міс.');
  });

  group('prep dishes in the catalog', () {
    final recipes = parseRecipes(File('assets/seed/recipes.json').readAsStringSync());
    final prep = recipes.where((r) => r.categories.contains(RecipeCategory.prep)).toList();

    test('storage times follow the food-safety advice for cooked food', () {
      for (final r in prep) {
        final s = r.storage!;
        // Cooked dishes keep 3-4 days in the fridge; cooked vegetable spreads in oil up to 5.
        expect(s.fridgeDays, inInclusiveRange(2, 5), reason: r.id);
        if (s.freezerDays != null) expect(s.freezerDays, inInclusiveRange(30, 180), reason: r.id);
      }
    });

  });

  test('a bad storage entry is refused', () {
    String one(String storage) =>
        '[{"id":"x","title":"X","servings":1,"minutes":1,"ingredients":[{"id":"a","amount":1,"unit":"g"}],'
        '"steps":["s"],"storage":$storage}]';
    expect(() => parseRecipes(one('{"fridge": 0}')), throwsFormatException);
    expect(() => parseRecipes(one('{"fridge": 3, "freezer": 5}')), throwsFormatException);
    expect(parseRecipes(one('{"fridge": 3, "freezer": 90}')).first.storage!.freezerDays, 90);
    expect(jsonDecode(one('{"fridge": 3}')), isA<List>());
  });
}
