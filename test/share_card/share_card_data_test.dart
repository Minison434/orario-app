import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/share_card/domain/share_card_data.dart';

Ingredient _ing(String id, String name) => Ingredient(id: id, name: name, aisle: Aisle.grocery);

Recipe _recipe({int minutes = 35, List<String> ids = const ['a', 'b']}) => Recipe(
      id: 'r1',
      title: '  Борщ  ',
      servings: 4,
      minutes: minutes,
      ingredients: [
        for (final id in ids)
          RecipeIngredient(ingredientId: id, quantity: Quantity.of(100, Unit.g)),
      ],
      steps: const ['step'],
    );

DishCost _cost({
  int perServingKop = 2500,
  int totalKop = 10000,
  Set<String> missing = const {},
  Set<String> sources = const {'silpo.ua'},
  DateTime? observed,
}) =>
    DishCost(
      totalUsed: Money(totalKop),
      perServing: Money(perServingKop),
      missingIngredientIds: missing,
      worstConfidence: Confidence.high,
      oldestObservedAt: observed ?? DateTime(2026, 10, 3),
      sourceRefs: sources,
    );

ShareCardData _build(Recipe recipe, {int portions = 4, DishCost? cost}) => buildShareCardData(
      recipe: recipe,
      portions: portions,
      catalog: {'a': _ing('a', 'Буряк'), 'b': _ing('b', 'Картопля')},
      cost: cost,
    );

void main() {
  group('title', () {
    test('is trimmed', () {
      expect(_build(_recipe()).title, 'Борщ');
    });
  });

  group('meta', () {
    test('is time and portions, without calories', () {
      expect(_build(_recipe()).meta, ['35 хв', '4 порції']);
    });

    test('drops time when minutes is 0', () {
      final data = _build(_recipe(minutes: 0));
      expect(data.meta, ['4 порції']);
    });

    test('portions use Ukrainian plural form', () {
      expect(_build(_recipe(), portions: 1).meta.last, '1 порція');
      expect(_build(_recipe(), portions: 5).meta.last, '5 порцій');
    });
  });

  group('price', () {
    test('complete real price is rounded to whole hryvnias', () {
      final data = _build(_recipe(), cost: _cost(perServingKop: 2550));
      expect(data.priceText, '26 грн за порцію');
    });

    test('null cost gives no price and no note', () {
      final data = _build(_recipe());
      expect(data.priceText, isNull);
      expect(data.priceNote, isNull);
    });

    test('no source refs gives no price', () {
      final data = _build(_recipe(), cost: _cost(sources: const {}));
      expect(data.priceText, isNull);
      expect(data.priceNote, isNull);
    });

    test('zero total gives no price', () {
      final data = _build(_recipe(), cost: _cost(totalKop: 0));
      expect(data.priceText, isNull);
    });

    test('missing oldestObservedAt gives no price', () {
      final cost = DishCost(
        totalUsed: const Money(10000),
        perServing: const Money(2500),
        missingIngredientIds: const {},
        worstConfidence: Confidence.high,
        oldestObservedAt: null,
        sourceRefs: const {'silpo.ua'},
      );
      final data = _build(_recipe(), cost: cost);
      expect(data.priceText, isNull);
      expect(data.priceNote, isNull);
    });

    test('rounding to 0 грн gives no price', () {
      final data = _build(_recipe(), cost: _cost(perServingKop: 49));
      expect(data.priceText, isNull);
      expect(data.priceNote, isNull);
    });

    test('rounding at 50 kopecks gives 1 грн', () {
      final data = _build(_recipe(), cost: _cost(perServingKop: 50));
      expect(data.priceText, '1 грн за порцію');
    });

    test('incomplete cost uses "від"', () {
      final data = _build(_recipe(), cost: _cost(missing: {'a'}));
      expect(data.priceText, 'від 25 грн за порцію');
    });

    test('thousands use a non-breaking space', () {
      final data = _build(_recipe(), cost: _cost(perServingKop: 149390));
      expect(data.priceText, '1\u00A0494 грн за порцію');
    });
  });

  group('price note', () {
    test('single real store with month', () {
      final data = _build(_recipe(), cost: _cost());
      expect(data.priceNote, 'ціни: Сільпо, жовтень 2026');
    });

    test('only demo prices', () {
      final data = _build(_recipe(), cost: _cost(sources: const {'демо'}));
      expect(data.priceNote, 'демо-ціни, жовтень 2026');
    });

    test('real and demo prices together', () {
      final data = _build(_recipe(),
          cost: _cost(sources: const {'silpo.ua', 'демо'}));
      expect(data.priceNote, 'ціни: Сільпо, частково демо, жовтень 2026');
    });

    test('several real stores are sorted and joined', () {
      final data = _build(_recipe(),
          cost: _cost(sources: const {'silpo.ua', 'www.atbmarket.com', 'novus.zakaz.ua'}));
      // Sorted by display name: Latin "Novus" comes before Cyrillic names.
      expect(data.priceNote, 'ціни: Novus, АТБ, Сільпо, жовтень 2026');
    });

    test('unknown host is shown as is', () {
      final data = _build(_recipe(), cost: _cost(sources: const {'shop.example'}));
      expect(data.priceNote, 'ціни: shop.example, жовтень 2026');
    });

    test('month comes from the oldest observation', () {
      final data = _build(_recipe(),
          cost: _cost(observed: DateTime(2025, 12, 15)));
      expect(data.priceNote, 'ціни: Сільпо, грудень 2025');
    });
  });

  group('ingredients', () {
    test('names come from catalog in recipe order', () {
      final data = _build(_recipe());
      expect(data.ingredients, ['Буряк', 'Картопля']);
    });

    test('unknown id is shown as id', () {
      final data = buildShareCardData(
        recipe: _recipe(ids: const ['zzz']),
        portions: 4,
        catalog: const {},
      );
      expect(data.ingredients, ['zzz']);
    });

    test('same names are not repeated', () {
      final data = buildShareCardData(
        recipe: _recipe(ids: const ['a', 'b', 'a']),
        portions: 4,
        catalog: {'a': _ing('a', 'Буряк'), 'b': _ing('b', 'Буряк')},
      );
      expect(data.ingredients, ['Буряк']);
    });

    List<String> names(int count) => [for (var i = 0; i < count; i++) 'p$i'];

    ShareCardData products(List<String> ids) => buildShareCardData(
          recipe: _recipe(ids: ids),
          portions: 4,
          catalog: {for (final id in ids) id: _ing(id, 'Name $id')},
        );

    test('exactly 6 products are all shown', () {
      final data = products(names(6));
      expect(data.ingredients.length, 6);
      expect(data.ingredients.last, 'Name p5');
      expect(data.moreText, isNull);
    });

    test('7 products give 6 names and "і ще 1"', () {
      final data = products(names(7));
      expect(data.ingredients.length, 6);
      expect(data.ingredients.last, 'Name p5');
      expect(data.moreText, 'і ще 1');
    });

    test('18 products give 6 names and "і ще 12"', () {
      final data = products(names(18));
      expect(data.ingredients, [for (var i = 0; i < 6; i++) 'Name p$i']);
      expect(data.moreText, 'і ще 12');
    });

    test('repeats do not count toward the limit', () {
      final data = products([...names(6), 'p0', 'p1']);
      expect(data.ingredients.length, 6);
      expect(data.moreText, isNull);
    });
  });
}
