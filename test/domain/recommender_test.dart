import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recommendations/domain/leftover_recommender.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';

import 'fixtures.dart';

Recipe recipe(
  String id,
  int servings,
  List<(String, num, Unit)> lines,
) =>
    Recipe(
      id: id,
      title: id,
      servings: servings,
      minutes: 10,
      ingredients: [
        for (final l in lines)
          RecipeIngredient(
            ingredientId: l.$1,
            quantity: Quantity.of(l.$2, l.$3),
            displayUnit: l.$3,
          ),
      ],
      steps: const ['x'],
    );

final kg = Quantity.of(1, Unit.kg);

// Borscht x4 buys: beet 1 kg (600 g used), onion 1 kg (150 g used),
// oil 1 l (30 ml used).
final prices = [
  price('beet', const Money.uah(20), kg),
  price('onion', const Money.uah(15), kg),
  price('oil', const Money.uah(70), Quantity.of(1, Unit.l)),
  price('egg', const Money.uah(60), Quantity.of(10, Unit.pcs)),
  price('salt', const Money.uah(12), kg),
];

final saladFull = recipe('salad_full', 2, [
  ('beet', 200, Unit.g),
  ('onion', 100, Unit.g),
]);
final saladBig = recipe('salad_big', 4, [
  ('beet', 1000, Unit.g), // leftover 400 g only
  ('onion', 400, Unit.g),
]);
final omelette2 = recipe('omelette_x', 2, [
  ('onion', 100, Unit.g),
  ('egg', 4, Unit.pcs), // no eggs left over: missing
]);
final soupMany = recipe('soup_many', 2, [
  ('egg', 2, Unit.pcs),
  ('salt', 5, Unit.g),
  ('beet', 100, Unit.g),
]);
final fried = recipe('fried_oil', 2, [
  ('onion', 100, Unit.g),
  ('oil', 2, Unit.tbsp), // 30 ml
]);

final allRecipes = [borscht, saladFull, saladBig, omelette2, soupMany, fried];

({LeftoverRecommender rec, List<Suggestion> out}) run({
  Set<String> exclude = const {'borscht'},
  int maxMissing = 2,
  int limit = 10,
  List<Recipe>? recipesList,
}) {
  final book = PriceBook(prices);
  final builder = ShoppingListBuilder(
    priceBook: book,
    ingredients: ingredients,
    recipes: {for (final r in allRecipes) r.id: r},
  );
  final list = builder.build(plan([entry('borscht', 4)]), cityId: kyiv);
  final rec = LeftoverRecommender(
    priceBook: book,
    ingredients: ingredients,
    maxMissing: maxMissing,
    limit: limit,
  );
  return (
    rec: rec,
    out: rec.recommend(
      list: list,
      recipes: recipesList ?? allRecipes,
      cityId: kyiv,
      excludeRecipeIds: exclude,
    ),
  );
}

void main() {
  group('leftover recommender', () {
    test('dishes fully covered by leftovers come first, best value first', () {
      final out = run().out;
      final full = out.takeWhile((s) => s.isFull).toList();
      expect(full.map((s) => s.recipe.id).toSet(),
          {'salad_full', 'salad_big', 'fried_oil'});
      for (var i = 1; i < full.length; i++) {
        expect(full[i - 1].usedValue.kopecks >= full[i].usedValue.kopecks, isTrue);
      }
      final salad = full.firstWhere((s) => s.recipe.id == 'salad_full');
      expect(salad.missing, isEmpty);
      expect(salad.portions, 2);
    });

    test('value of used leftovers is priced per unit', () {
      final s = run().out.firstWhere((s) => s.recipe.id == 'salad_full');
      // beet 200 g of 1 kg at 20,00 = 4,00; onion 100 g of 1 kg at 15,00 = 1,50
      expect(s.usedValue, const Money(400 + 150));
    });

    test('oil in spoons is matched against litres of leftover (density)', () {
      final s = run().out.firstWhere((s) => s.recipe.id == 'fried_oil');
      expect(s.isFull, isTrue);
      // onion 100 g = 1,50; oil 30 ml of 1 l at 70,00 = 2,10
      expect(s.usedValue, const Money(150 + 210));
    });

    test('portions are reduced to what leftovers allow', () {
      final s = run().out.firstWhere((s) => s.recipe.id == 'salad_big');
      // 4 servings need 1000 g beet but only 400 g remain: 1 serving = 250 g
      // beet and 100 g onion, 1 portion fits (2 would need 500 g).
      expect(s.isFull, isTrue);
      expect(s.portions, 1);
    });

    test('partial match lists missing items with the cost of whole packs', () {
      final s = run().out.firstWhere((s) => s.recipe.id == 'omelette_x');
      expect(s.isFull, isFalse);
      expect(s.coveredIngredientIds, ['onion']);
      expect(s.missing.single.ingredientId, 'egg');
      expect(s.missing.single.shortfall, Quantity.of(4, Unit.pcs));
      expect(s.extraCost, const Money.uah(60)); // one pack of 10 eggs
    });

    test('full matches come before partial ones', () {
      final out = run().out;
      final firstPartial = out.indexWhere((s) => !s.isFull);
      expect(firstPartial, greaterThan(0));
      expect(out.sublist(0, firstPartial).every((s) => s.isFull), isTrue);
      expect(out.sublist(firstPartial).every((s) => !s.isFull), isTrue);
    });

    test('planned recipes are not suggested again', () {
      final out = run(exclude: {'borscht', 'salad_full'}).out;
      expect(out.any((s) => s.recipe.id == 'salad_full'), isFalse);
      expect(run(exclude: const {}).out.any((s) => s.recipe.id == 'borscht'), isTrue);
    });

    test('too many missing ingredients or too little coverage are dropped', () {
      final all = run().out;
      // soup_many: 1 of 3 lines covered (beet), 2 missing -> coverage < half.
      expect(all.any((s) => s.recipe.id == 'soup_many'), isFalse);
      // With zero allowed missing only full matches stay.
      final strict = run(maxMissing: 0).out;
      expect(strict.every((s) => s.isFull), isTrue);
    });

    test('result is limited', () {
      expect(run(limit: 2).out.length, 2);
    });

    test('no leftovers or an empty list give no suggestions', () {
      final book = PriceBook(prices);
      final builder = ShoppingListBuilder(
        priceBook: book,
        ingredients: ingredients,
        recipes: {for (final r in allRecipes) r.id: r},
      );
      final rec = LeftoverRecommender(priceBook: book, ingredients: ingredients);
      final empty = builder.build(plan([]), cityId: kyiv);
      expect(rec.recommend(list: empty, recipes: allRecipes, cityId: kyiv), isEmpty);
    });

    test('items without a price give no leftovers to use', () {
      final book = PriceBook([price('beet', const Money.uah(20), kg)]);
      final builder = ShoppingListBuilder(
        priceBook: book,
        ingredients: ingredients,
        recipes: {for (final r in allRecipes) r.id: r},
      );
      final list = builder.build(plan([entry('borscht', 4)]), cityId: kyiv);
      final rec = LeftoverRecommender(priceBook: book, ingredients: ingredients);
      final out = rec.recommend(
        list: list,
        recipes: [saladFull],
        cityId: kyiv,
      );
      // onion has no price, so it cannot be used from leftovers.
      expect(out.single.isFull, isFalse);
      expect(out.single.missing.single.ingredientId, 'onion');
    });
  });
}
