import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/features/recipes/domain/quick_filters.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/domain/recipe_sort.dart';

Recipe _r(String id, {String? title, int minutes = 10, bool isOwn = false}) => Recipe(
      id: id,
      title: title ?? id,
      servings: 1,
      minutes: minutes,
      ingredients: const [],
      steps: const [],
      isOwn: isOwn,
    );

List<String> _ids(List<Recipe> rs) => [for (final r in rs) r.id];

void main() {
  final a = _r('a', minutes: 10, isOwn: true);
  final b = _r('b', minutes: 30);
  final c = _r('c', minutes: 60, isOwn: true);
  final all = [a, b, c];
  final prices = {'a': const Money.uah(20), 'c': const Money.uah(50)}; // b has no price
  Money? priceOf(Recipe r) => prices[r.id];

  group('QuickFilters', () {
    test('isEmpty only when nothing is enabled', () {
      expect(const QuickFilters().isEmpty, isTrue);
      expect(const QuickFilters(maxMinutes: 5).isEmpty, isFalse);
      expect(const QuickFilters(ownOnly: true).isEmpty, isFalse);
    });

    test('empty filters keep everything in order', () {
      expect(_ids(applyQuickFilters(all, const QuickFilters())), ['a', 'b', 'c']);
    });

    test('maxMinutes is inclusive', () {
      expect(_ids(applyQuickFilters(all, const QuickFilters(maxMinutes: 30))), ['a', 'b']);
    });

    test('maxServingPrice excludes recipes with no price', () {
      final out = applyQuickFilters(
        all,
        const QuickFilters(maxServingPrice: Money.uah(30)),
        servingPrice: priceOf,
      );
      expect(_ids(out), ['a']);
    });

    test('price filter without a price callback gives nothing', () {
      final out = applyQuickFilters(all, const QuickFilters(maxServingPrice: Money.uah(100)));
      expect(out, isEmpty);
    });

    test('price limit is inclusive', () {
      final out = applyQuickFilters(
        all,
        const QuickFilters(maxServingPrice: Money.uah(50)),
        servingPrice: priceOf,
      );
      expect(_ids(out), ['a', 'c']);
    });

    test('highProtein keeps only recipes the callback accepts', () {
      final out = applyQuickFilters(
        all,
        const QuickFilters(highProtein: true),
        isHighProtein: (r) => r.id != 'b',
      );
      expect(_ids(out), ['a', 'c']);
    });

    test('highProtein without a callback gives nothing', () {
      expect(applyQuickFilters(all, const QuickFilters(highProtein: true)), isEmpty);
    });

    test('ownOnly keeps own recipes', () {
      expect(_ids(applyQuickFilters(all, const QuickFilters(ownOnly: true))), ['a', 'c']);
    });

    test('savedOnly keeps saved ids', () {
      final out = applyQuickFilters(
        all,
        const QuickFilters(savedOnly: true),
        savedIds: {'b', 'c'},
      );
      expect(_ids(out), ['b', 'c']);
    });

    test('savedOnly with no saved ids gives nothing', () {
      expect(applyQuickFilters(all, const QuickFilters(savedOnly: true)), isEmpty);
    });

    test('filters combine with AND', () {
      final out = applyQuickFilters(
        all,
        const QuickFilters(maxMinutes: 30, ownOnly: true),
        servingPrice: priceOf,
      );
      expect(_ids(out), ['a']);

      final none = applyQuickFilters(
        all,
        const QuickFilters(maxMinutes: 10, savedOnly: true),
        savedIds: {'b'},
      );
      expect(none, isEmpty);
    });
  });

  group('sortRecipes byPrice', () {
    test('cheapest first, no price at the end, equal prices alphabetical', () {
      final rs = [
        _r('x', title: 'Яблуко'),
        _r('y', title: 'Борщ'),
        _r('z', title: 'Вареники'),
        _r('w', title: 'Ананас'),
      ];
      final p = {
        'x': const Money.uah(10),
        'y': const Money.uah(5),
        'z': const Money.uah(10),
      };
      final out = sortRecipes(rs, RecipeSort.byPrice, prices: p);
      // y (5), then equal 10: x "Яблуко" and z "Вареники" alphabetical, then no price w.
      expect(_ids(out), ['y', 'z', 'x', 'w']);
    });
  });

  group('sortRecipes byNewest', () {
    test('newest first, no date after all dated ones, keeping original order', () {
      final rs = [_r('p'), _r('q'), _r('r'), _r('s')];
      final dates = {
        'q': DateTime(2026, 1, 1),
        'r': DateTime(2026, 6, 1),
      };
      final out = sortRecipes(rs, RecipeSort.byNewest, addedAt: dates);
      expect(_ids(out), ['r', 'q', 'p', 's']);
    });
  });
}
