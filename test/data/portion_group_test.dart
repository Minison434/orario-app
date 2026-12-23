import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/portion/domain/portion_profile.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

void main() {
  final json = File('assets/seed/recipes.json').readAsStringSync();
  final recipes = parseRecipes(json);

  test('every soup and salad recipe has its portion group', () {
    for (final r in recipes) {
      if (r.categories.contains(RecipeCategory.soups)) expect(r.portionGroup, DishGroup.soup, reason: r.title);
      if (r.categories.contains(RecipeCategory.salads)) expect(r.portionGroup, DishGroup.salad, reason: r.title);
    }
  });

  test('sweet and quick dishes never get a main-course group', () {
    for (final r in recipes) {
      if (r.categories.contains(RecipeCategory.desserts) || r.categories.contains(RecipeCategory.sandwiches)) {
        expect(r.portionGroup, isNull, reason: r.title);
      }
    }
  });

  test('an unknown portion group is a data error', () {
    final list = jsonDecode(json) as List<dynamic>;
    (list.first as Map<String, dynamic>)['portionGroup'] = 'pizza';
    expect(() => parseRecipes(jsonEncode(list)), throwsFormatException);
  });
}
