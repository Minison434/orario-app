import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/recipe_search.dart';

String _read(String name) => File('assets/seed/$name').readAsStringSync();

void main() {
  final ingredients = parseIngredients(_read('ingredients.json'));
  final recipes = parseRecipes(_read('recipes.json'));
  final index = RecipeSearchIndex(recipes, ingredients);

  List<String> titles(String query) => [for (final r in index.search(query)) r.title];
  List<String> ids(String query) => [for (final r in index.search(query)) r.id];

  group('searchFold', () {
    test('lowercases, drops apostrophes, folds ґ to г and є to е', () {
      expect(searchFold('Ґудзик  Єгор’ '), 'гудзик егор');
      expect(searchFold("м'ясо"), 'мясо');
      expect(searchFold('м’ясо ʼ‘`'), 'мясо');
    });
  });

  group('RecipeSearchIndex.search', () {
    test('beet word forms all find Борщ', () {
      expect(titles('буряк'), contains('Борщ'));
      expect(titles('буряка'), contains('Борщ'));
      expect(titles('бурячок'), contains('Борщ'));
    });

    test('empty and blank queries return all recipes in order', () {
      expect(ids(''), [for (final r in recipes) r.id]);
      expect(ids('   '), [for (final r in recipes) r.id]);
    });

    test('ґ matches г', () {
      expect(ids('ґ'), ids('г'));
    });

    test('борщу does not return flour dishes', () {
      // matchCatalog alone links "борщу" to "борошно"; the junk guard rejects it.
      expect(index.search('борщу'), isEmpty);
      final flour = titles('борошно');
      expect(flour, isNotEmpty);
    });

    test('картопля does not return dishes with curry powder only', () {
      final found = index.search('картопля');
      expect(found, isNotEmpty);
      expect(titles('картопля'), isNot(contains('Рис із куркою каррі')));
      for (final r in found) {
        final hasPotato = r.ingredients.any((l) => l.ingredientId == 'potato');
        expect(hasPotato || r.title.toLowerCase().contains('картопл'), isTrue, reason: r.title);
      }
    });

    test('борщ does not return dishes that only share flour', () {
      final found = index.search('борщ');
      expect(found, isNotEmpty);
      for (final r in found) {
        expect(r.title.toLowerCase(), contains('борщ'), reason: r.title);
      }
    });

    test('буряка finds Борщ', () {
      final found = titles('буряка');
      expect(found, contains('Борщ'));
    });

    test('several words must all match (AND)', () {
      final found = titles('буряк картопля');
      expect(found, contains('Борщ'));
      expect(found, isNot(contains('Картопляне пюре')));
    });
  });
}
