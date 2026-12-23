import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/uk_compare.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/domain/recipe_sort.dart';
import 'package:my_app/features/recipes/presentation/category_labels.dart';
import 'package:my_app/core/units/quantity.dart';

Recipe r(String id, String title, int minutes, [List<RecipeCategory> cats = const []]) =>
    Recipe(
      id: id,
      title: title,
      servings: 2,
      minutes: minutes,
      ingredients: [
        RecipeIngredient(ingredientId: 'x', quantity: Quantity.of(1, Unit.g)),
      ],
      steps: const ['s'],
      categories: cats,
    );

List<String> ids(List<Recipe> l) => [for (final x in l) x.id];

void main() {
  group('Ukrainian alphabet order', () {
    test('і, ї, є, ґ sit in their own places', () {
      final words = ['Яйця', 'Їжа', 'Іграшка', 'Ґанок', 'Євро', 'Гриби', 'Жито', 'Ананас', 'Єнот', 'Дім'];
      words.sort(compareUk);
      expect(words, ['Ананас', 'Гриби', 'Ґанок', 'Дім', 'Євро', 'Єнот', 'Жито', 'Іграшка', 'Їжа', 'Яйця']);
    });

    test('case does not matter and prefixes come first', () {
      expect(compareUk('борщ', 'Борщ'), 0);
      expect(compareUk('Суп', 'Суп із грибами') < 0, isTrue);
      expect(compareUk('Омлет', 'Омлет із сиром') < 0, isTrue);
    });

    test('digits and latin letters do not crash and go before cyrillic', () {
      expect(compareUk('3 сири', 'Борщ') < 0, isTrue);
      expect(compareUk('Burger', 'Борщ') < 0, isTrue);
    });
  });

  group('sortRecipes', () {
    final list = [
      r('c', 'Яєчня', 10),
      r('a', 'Борщ', 70),
      r('d', 'Їжак', 10),
      r('b', 'Вівсянка', 15),
    ];

    test('default keeps the original order', () {
      expect(ids(sortRecipes(list, RecipeSort.byDefault)), ['c', 'a', 'd', 'b']);
    });

    test('by name follows the Ukrainian alphabet', () {
      expect(ids(sortRecipes(list, RecipeSort.byName)), ['a', 'b', 'd', 'c']);
    });

    test('by time: shortest first, equal times alphabetical', () {
      expect(ids(sortRecipes(list, RecipeSort.byTime)), ['d', 'c', 'b', 'a']);
    });

    test('by rating: best first, unrated keep their order', () {
      final out = sortRecipes(list, RecipeSort.byRating, ratings: {'b': 5, 'a': 3});
      expect(ids(out), ['b', 'a', 'c', 'd']);
    });

    test('does not change the input list', () {
      final copy = [...list];
      sortRecipes(list, RecipeSort.byName);
      expect(ids(list), ids(copy));
    });
  });

  group('categories', () {
    final list = [
      r('a', 'А', 1, [RecipeCategory.burgers]),
      r('b', 'Б', 1, [RecipeCategory.japanese, RecipeCategory.breakfast]),
      r('c', 'В', 1),
    ];

    test('filter by category, null means all', () {
      expect(ids(filterByCategory(list, null)), ['a', 'b', 'c']);
      expect(ids(filterByCategory(list, RecipeCategory.breakfast)), ['b']);
      expect(ids(filterByCategory(list, RecipeCategory.chinese)), isEmpty);
    });

    test('every category has a Ukrainian label', () {
      for (final c in RecipeCategory.values) {
        expect(categoryLabel(c).trim(), isNotEmpty, reason: c.name);
      }
      expect(categoryLabel(RecipeCategory.burgers), 'Бургери');
      expect(categoryLabel(RecipeCategory.japanese), 'Японська кухня');
      expect(categoryLabel(RecipeCategory.chinese), 'Китайська кухня');
      expect(categoryLabel(RecipeCategory.home), 'Домашні страви');
    });

    test('parser reads categories and rejects unknown ones', () {
      final ok = parseRecipes('[{"id":"a","categories":["burgers","home"],"title":"A",'
          '"servings":1,"minutes":1,"ingredients":[{"id":"x","amount":1,"unit":"g"}],"steps":["s"]}]');
      expect(ok.single.categories, [RecipeCategory.burgers, RecipeCategory.home]);
      final none = parseRecipes('[{"id":"a","title":"A","servings":1,"minutes":1,'
          '"ingredients":[{"id":"x","amount":1,"unit":"g"}],"steps":["s"]}]');
      expect(none.single.categories, isEmpty);
      expect(
        () => parseRecipes('[{"id":"a","categories":["pizza"],"title":"A","servings":1,"minutes":1,'
            '"ingredients":[{"id":"x","amount":1,"unit":"g"}],"steps":["s"]}]'),
        throwsFormatException,
      );
    });
  });

  group('seed recipes by category', () {
    final recipes = parseRecipes(File('assets/seed/recipes.json').readAsStringSync());

    test('every recipe has at least one category', () {
      for (final x in recipes) {
        expect(x.categories, isNotEmpty, reason: x.id);
      }
    });

  });
}
