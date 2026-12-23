import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recommendations/data/recommendation_providers.dart';
import 'package:my_app/features/recommendations/domain/leftover_recommender.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';

import 'fixtures.dart';

// Fresh milk spoils in 2 days, rice keeps a year, the big pack of beet 20 days.
const milkI = Ingredient(id: 'milk', name: 'Молоко', aisle: Aisle.dairy, shelfLifeDays: 2);
const riceI = Ingredient(id: 'rice', name: 'Рис', aisle: Aisle.grocery, shelfLifeDays: 365);
const beetI = Ingredient(id: 'beet', name: 'Буряк', aisle: Aisle.produce, shelfLifeDays: 20);
const onionI = Ingredient(id: 'onion', name: 'Цибуля', aisle: Aisle.produce, shelfLifeDays: 30);
const eggI = Ingredient(id: 'egg', name: 'Яйця', aisle: Aisle.dairy, gramsPerPiece: 55, shelfLifeDays: 25);
const meatI = Ingredient(id: 'meat', name: 'Фарш', aisle: Aisle.meat, shelfLifeDays: 2);
const saltI = Ingredient(id: 'salt', name: 'Сіль', aisle: Aisle.grocery, shelfLifeDays: 700);
const oilI = Ingredient(id: 'oil', name: 'Олія', aisle: Aisle.grocery, gramsPerLiter: 920, shelfLifeDays: 365);

final ing = {for (final i in [milkI, riceI, beetI, onionI, eggI, meatI, saltI, oilI]) i.id: i};

Recipe r(String id, int servings, List<(String, num, Unit)> lines, [List<RecipeCategory> cats = const []]) => Recipe(
      id: id,
      title: id,
      servings: servings,
      minutes: 10,
      categories: cats,
      steps: const ['x'],
      ingredients: [
        for (final l in lines)
          RecipeIngredient(ingredientId: l.$1, quantity: Quantity.of(l.$2, l.$3), displayUnit: l.$3),
      ],
    );

final kg = Quantity.of(1, Unit.kg);
final book = PriceBook([
  price('milk', const Money.uah(40), Quantity.of(1, Unit.l)),
  price('rice', const Money.uah(50), kg),
  price('beet', const Money.uah(20), kg),
  price('onion', const Money.uah(15), kg),
  price('egg', const Money.uah(60), Quantity.of(10, Unit.pcs)),
  price('meat', const Money.uah(150), kg),
  price('salt', const Money.uah(12), kg),
  price('oil', const Money.uah(70), Quantity.of(1, Unit.l)),
]);

// The planned dish buys full packs of everything, so a lot stays over.
final bigPlan = r('big_plan', 2, [
  ('milk', 200, Unit.ml),
  ('rice', 100, Unit.g),
  ('beet', 100, Unit.g),
  ('onion', 50, Unit.g),
  ('egg', 2, Unit.pcs),
  ('meat', 100, Unit.g),
]);

// A real dish: meat, onion, beet (3 real ingredients).
final stew = r('stew', 2, [('meat', 200, Unit.g), ('onion', 100, Unit.g), ('beet', 100, Unit.g), ('salt', 5, Unit.g)]);
// A plain side: rice with salt (1 real ingredient).
final plainRice = r('plain_rice', 2, [('rice', 200, Unit.g), ('salt', 5, Unit.g)]);
// A side by category even with several lines.
final sideCat = r('side_cat', 2, [('onion', 100, Unit.g), ('beet', 100, Unit.g), ('oil', 10, Unit.ml)], [RecipeCategory.sides]);
// Uses milk, which spoils first.
final milkPorridge = r('milk_dish', 2, [('milk', 300, Unit.ml), ('egg', 2, Unit.pcs), ('onion', 50, Unit.g)]);

List<Suggestion> run(List<Recipe> candidates, {DateTime? purchase, DateTime? today}) {
  final builder = ShoppingListBuilder(
    priceBook: book,
    ingredients: ing,
    recipes: {bigPlan.id: bigPlan},
  );
  final list = builder.build(plan([entry('big_plan', 2)]), cityId: kyiv);
  return LeftoverRecommender(priceBook: book, ingredients: ing).recommend(
    list: list,
    recipes: candidates,
    cityId: kyiv,
    excludeRecipeIds: {'big_plan'},
    purchaseDate: purchase,
    today: today,
  );
}

void main() {
  final bought = DateTime.utc(2026, 10, 12);

  group('simple dishes', () {
    test('a side by category, or with at most two real ingredients, is simple', () {
      expect(isSimpleDish(plainRice), isTrue);
      expect(isSimpleDish(sideCat), isTrue);
      expect(isSimpleDish(stew), isFalse);
      expect(isSimpleDish(milkPorridge), isFalse);
    });

    test('real dishes come before plain sides, even when the side fits better', () {
      final out = run([plainRice, sideCat, stew], purchase: bought, today: bought);
      expect(out.map((s) => s.recipe.id).last, anyOf('plain_rice', 'side_cat'));
      expect(out.first.recipe.id, 'stew');
      expect(out.where((s) => s.isSimple).length, 2);
      expect(out.indexWhere((s) => s.isSimple) > out.indexWhere((s) => !s.isSimple), isTrue);
    });
  });

  group('use-by dates', () {
    test('a dish with leftover milk is good for 2 days, the earliest ingredient counts', () {
      final s = run([milkPorridge], purchase: bought, today: bought).single;
      expect(s.useBy, DateTime.utc(2026, 10, 14)); // milk: 12 + 2
      expect(s.spoilsSoon(bought), isTrue);
      expect(s.spoilsSoon(DateTime.utc(2026, 10, 10), days: 1), isFalse);
    });

    test('without a purchase date there are no use-by dates', () {
      final s = run([milkPorridge]).single;
      expect(s.useBy, isNull);
      expect(s.spoilsSoon(bought), isFalse);
    });

    test('a dish whose leftovers have already spoiled is dropped', () {
      final out = run([milkPorridge, stew], purchase: bought, today: DateTime.utc(2026, 10, 20));
      expect(out.map((s) => s.recipe.id), isNot(contains('milk_dish'))); // milk until the 14th
      expect(out.map((s) => s.recipe.id), isNot(contains('stew'))); // meat until the 14th too
    });

    test('among real dishes the one that spoils first comes first', () {
      final longLived = r('long', 2, [('onion', 100, Unit.g), ('beet', 100, Unit.g), ('egg', 2, Unit.pcs)]);
      final out = run([longLived, milkPorridge], purchase: bought, today: bought);
      expect(out.map((s) => s.recipe.id), ['milk_dish', 'long']);
    });
  });

  group('plan span', () {
    final today = DateTime.utc(2026, 10, 14);

    test('covers the whole plan, ignoring the screen, and is capped', () {
      expect(planSpan(const MealPlan([]), today: today), isNull);
      final p = plan([entry('a', 1, day: 9), entry('a', 1, day: 2), entry('a', 1, day: 5)]);
      final span = planSpan(p, today: today)!;
      expect(span.start, DateTime.utc(2026, 10, 14));
      expect(span.end, DateTime.utc(2026, 10, 21));
      final far = plan([entry('a', 1), entry('a', 1, day: 400)]);
      expect(planSpan(far, today: today, maxDays: 62)!.days, 62);
    });

    test('entries before the current week are ignored', () {
      // Monday 2026-10-12 is the start of this week; day -1 is Sunday 2026-10-11.
      final mixed = plan([entry('a', 1, day: -1), entry('a', 1, day: 2), entry('a', 1, day: 5)]);
      final span = planSpan(mixed, today: today)!;
      expect(span.start, DateTime.utc(2026, 10, 14));
      expect(span.end, DateTime.utc(2026, 10, 17));
    });

    test('only entries before the current week give null', () {
      final old = plan([entry('a', 1, day: -1), entry('a', 1, day: -30)]);
      expect(planSpan(old, today: today), isNull);
    });
  });

  group('shelf life in the seed data', () {
    final seedIngredients = parseIngredients(File('assets/seed/ingredients.json').readAsStringSync());

    test('every ingredient has an approximate shelf life of 1 to 730 days', () {
      for (final i in seedIngredients.values) {
        expect(i.shelfLifeDays, isNotNull, reason: i.id);
        expect(i.shelfLifeDays!, inInclusiveRange(1, 730), reason: i.id);
      }
    });

    test('fresh food is short, dry goods are long', () {
      int d(String id) => seedIngredients[id]!.shelfLifeDays!;
      for (final id in ['chicken_fillet', 'minced_meat', 'hake', 'baguette', 'dill']) {
        expect(d(id), lessThanOrEqualTo(5), reason: id);
      }
      for (final id in ['rice', 'buckwheat', 'pasta', 'sugar', 'salt', 'canned_corn']) {
        expect(d(id), greaterThanOrEqualTo(180), reason: id);
      }
      expect(d('milk'), lessThan(d('cheese')));
    });
  });

}
