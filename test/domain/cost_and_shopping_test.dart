import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/period_summary.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';

import 'fixtures.dart';

CostCalculator calc(List<Price> prices) =>
    CostCalculator(priceBook: PriceBook(prices), ingredients: ingredients);

ShoppingListBuilder shop(List<Price> prices) => ShoppingListBuilder(
      priceBook: PriceBook(prices),
      ingredients: ingredients,
      recipes: recipes,
    );

final kg = Quantity.of(1, Unit.kg);

void main() {
  group('PriceBook.cheapest', () {
    test('picks the lowest price per unit in the city', () {
      final small = price('onion', const Money.uah(10), Quantity.of(500, Unit.g));
      final big = price('onion', const Money.uah(15), kg);
      final other = price('onion', const Money.uah(1), kg, city: 'lviv');
      final book = PriceBook([small, big, other]);
      expect(book.cheapest('onion', kyiv), same(big));
      expect(book.cheapest('onion', 'lviv'), same(other));
      expect(book.cheapest('beet', kyiv), isNull);
    });
  });

  group('dish cost (used quantity only)', () {
    test('worked example: 2 portions of borscht', () {
      // 600 g beet for 4 servings -> 300 g for 2. Pack 1 kg = 20.00 -> 6.00.
      // 150 g onion -> 75 g. Pack 1 kg = 16.00 -> 1.20.
      // 2 tbsp oil = 30 ml -> 15 ml. Pack 1 l = 70.00 -> 1.05.
      final cost = calc([
        price('beet', const Money.uah(20), kg),
        price('onion', const Money.uah(16), kg),
        price('oil', const Money.uah(70), Quantity.of(1, Unit.l)),
      ]).dishCost(borscht, portions: 2, cityId: kyiv);

      expect(cost.totalUsed, const Money(600 + 120 + 105));
      expect(cost.totalUsed, const Money(825));
      expect(cost.perServing, const Money(413)); // 8.25 / 2 = 4.125 -> 4.13
      expect(cost.isComplete, isTrue);
    });

    test('oil priced by weight uses the density', () {
      // 2 tbsp = 30 ml -> 27.6 g. Pack 900 g = 60.00 -> 1.84.
      final cost = calc([
        price('beet', const Money.uah(20), kg),
        price('onion', const Money.uah(16), kg),
        price('oil', const Money.uah(60), Quantity.of(900, Unit.g)),
      ]).dishCost(borscht, portions: 4, cityId: kyiv);
      // beet 600 g = 12.00, onion 150 g = 2.40, oil 30 ml = 1.84
      expect(cost.totalUsed, const Money(1200 + 240 + 184));
    });

    test('missing price is reported and totals are lower bounds', () {
      final cost = calc([price('beet', const Money.uah(20), kg)])
          .dishCost(borscht, portions: 4, cityId: kyiv);
      expect(cost.totalUsed, const Money(1200));
      expect(cost.missingIngredientIds, {'onion', 'oil'});
      expect(cost.isComplete, isFalse);
    });

    test('unit mismatch without density counts as missing', () {
      // Onion priced per piece, recipe in grams, no density -> mismatch.
      final cost = calc([
        price('beet', const Money.uah(20), kg),
        price('onion', const Money.uah(5), Quantity.of(1, Unit.pcs)),
        price('oil', const Money.uah(70), Quantity.of(1, Unit.l)),
      ]).dishCost(borscht, portions: 4, cityId: kyiv);
      expect(cost.missingIngredientIds, {'onion'});
    });

    test('reports weakest confidence and oldest date', () {
      final cost = calc([
        price('beet', const Money.uah(20), kg, confidence: Confidence.high),
        price('onion', const Money.uah(16), kg,
            confidence: Confidence.low, at: DateTime(2026, 10, 1)),
        price('oil', const Money.uah(70), Quantity.of(1, Unit.l),
            confidence: Confidence.medium),
      ]).dishCost(borscht, portions: 4, cityId: kyiv);
      expect(cost.worstConfidence, Confidence.low);
      expect(cost.oldestObservedAt, DateTime(2026, 10, 1));
    });
  });

  group('shopping list (whole packs)', () {
    final prices = [
      price('beet', const Money.uah(20), kg),
      price('onion', const Money.uah(15), kg),
      price('oil', const Money.uah(70), Quantity.of(1, Unit.l)),
      price('egg', const Money.uah(60), Quantity.of(10, Unit.pcs)),
    ];

    test('merges duplicates and rounds up to packs', () {
      // borscht x4: 150 g onion. omelette x2: 250 g onion. Sum 400 g -> 1 pack.
      final list = shop(prices).build(
        plan([entry('borscht', 4), entry('omelette', 2, day: 1)]),
        cityId: kyiv,
      );
      final onionItem = list.items.firstWhere((i) => i.ingredientId == 'onion');
      expect(onionItem.needed, Quantity.of(400, Unit.g));
      expect(onionItem.packs, 1);
      expect(onionItem.cost, const Money.uah(15));
      expect(list.items.where((i) => i.ingredientId == 'onion'), hasLength(1));
    });

    test('exactly one pack stays one pack, one gram more is two', () {
      // omelette x8 = 1000 g onion exactly; x8 plus borscht x1 adds 37.5 g.
      final exact = shop(prices).build(plan([entry('omelette', 8)]), cityId: kyiv);
      expect(exact.items.firstWhere((i) => i.ingredientId == 'onion').packs, 1);

      final over = shop(prices).build(
        plan([entry('omelette', 8), entry('borscht', 1, day: 1)]),
        cityId: kyiv,
      );
      expect(over.items.firstWhere((i) => i.ingredientId == 'onion').packs, 2);
    });

    test('purchase total sums whole packs; eggs by pieces', () {
      // omelette x2 -> 4 eggs, 1 pack of 10 = 60.00. onion 250 g -> 15.00.
      final list = shop(prices).build(plan([entry('omelette', 2)]), cityId: kyiv);
      expect(list.purchaseTotal, const Money.uah(75));
      expect(list.hasIssues, isFalse);
    });

    test('items without price are flagged and excluded from the total', () {
      final list = shop([price('onion', const Money.uah(15), kg)])
          .build(plan([entry('omelette', 2)]), cityId: kyiv);
      final eggItem = list.items.firstWhere((i) => i.ingredientId == 'egg');
      expect(eggItem.issue, ShoppingIssue.noPrice);
      expect(eggItem.cost, isNull);
      expect(list.purchaseTotal, const Money.uah(15));
      expect(list.hasIssues, isTrue);
    });

    test('groups by aisle in a fixed order', () {
      final list = shop(prices).build(
        plan([entry('borscht', 4), entry('omelette', 2)]),
        cityId: kyiv,
      );
      expect(list.byAisle.keys.toList(),
          [Aisle.produce, Aisle.dairy, Aisle.grocery]);
    });

    test('50 g of garlic means one whole 100 g pack, with leftover', () {
      final garlic = [
        price('garlic', const Money.uah(18), Quantity.of(100, Unit.g)),
        price('onion', const Money.uah(15), kg),
        price('beet', const Money.uah(20), kg),
        price('oil', const Money.uah(70), Quantity.of(1, Unit.l)),
      ];
      // borscht has no garlic: use a custom recipe with 50 g of garlic.
      final r = Recipe(
        id: 'garlic_dish',
        title: 'Часникова',
        servings: 2,
        minutes: 5,
        ingredients: [
          RecipeIngredient(ingredientId: 'garlic', quantity: Quantity.of(50, Unit.g)),
        ],
        steps: const ['x'],
      );
      final builder = ShoppingListBuilder(
        priceBook: PriceBook(garlic),
        ingredients: {
          ...ingredients,
          'garlic': const Ingredient(id: 'garlic', name: 'Часник', aisle: Aisle.produce),
        },
        recipes: {r.id: r},
      );
      final list = builder.build(plan([entry('garlic_dish', 2)]), cityId: kyiv);
      final item = list.items.single;
      expect(item.needed, Quantity.of(50, Unit.g));
      expect(item.packs, 1);
      expect(item.ordered, Quantity.of(100, Unit.g));
      expect(item.leftover, Quantity.of(50, Unit.g));
      expect(item.cost, const Money.uah(18));
    });

    test('minimum order packs raise the amount to buy', () {
      final p = Price(
        ingredientId: 'onion',
        storeId: 's',
        cityId: kyiv,
        price: const Money.uah(15),
        packSize: kg,
        observedAt: observed,
        sourceType: PriceSourceType.manualCsv,
        sourceRef: 'демо',
        confidence: Confidence.demo,
        minPacks: 2,
      );
      final list = shop([p]).build(plan([entry('omelette', 2)]), cityId: kyiv);
      final item = list.items.firstWhere((i) => i.ingredientId == 'onion');
      expect(item.needed, Quantity.of(250, Unit.g));
      expect(item.packs, 2); // minimum, although 1 pack would be enough
      expect(item.cost, const Money.uah(30));
      expect(item.leftover, Quantity.of(1750, Unit.g));
    });

    test('minimum order does not lower a larger need', () {
      final p = Price(
        ingredientId: 'onion',
        storeId: 's',
        cityId: kyiv,
        price: const Money.uah(15),
        packSize: Quantity.of(500, Unit.g),
        observedAt: observed,
        sourceType: PriceSourceType.manualCsv,
        sourceRef: 'демо',
        confidence: Confidence.demo,
        minPacks: 2,
      );
      // omelette x8: 1000 g onion = 2 packs of 500 g, which equals the minimum.
      final list = shop([p]).build(plan([entry('omelette', 8)]), cityId: kyiv);
      expect(list.items.firstWhere((i) => i.ingredientId == 'onion').packs, 2);
      // omelette x16: 2000 g = 4 packs, above the minimum.
      final more = shop([p]).build(plan([entry('omelette', 16)]), cityId: kyiv);
      expect(more.items.firstWhere((i) => i.ingredientId == 'onion').packs, 4);
    });

    test('leftover is zero when the need fills whole packs exactly', () {
      final list = shop(prices).build(plan([entry('omelette', 8)]), cityId: kyiv);
      final item = list.items.firstWhere((i) => i.ingredientId == 'onion');
      expect(item.leftover, Quantity.of(0, Unit.g));
    });

    test('empty plan gives an empty list', () {
      final list = shop(prices).build(plan([]), cityId: kyiv);
      expect(list.items, isEmpty);
      expect(list.purchaseTotal, Money.zero);
    });
  });

  group('week summary: two numbers', () {
    test('dish cost is lower than purchase cost', () {
      final prices = [
        price('beet', const Money.uah(20), kg),
        price('onion', const Money.uah(15), kg),
        price('oil', const Money.uah(70), Quantity.of(1, Unit.l)),
      ];
      final summary = summarizePeriod(
        plan: plan([entry('borscht', 2)]),
        range: DateRange.week(DateTime.utc(2026, 10, 14)),
        recipes: recipes,
        calculator: calc(prices),
        shoppingBuilder: shop(prices),
        cityId: kyiv,
      );
      // used: beet 300 g = 6.00, onion 75 g = 1.13 (1.125), oil 15 ml = 1.05.
      // Each dish is summed as shown (whole hryvnias): 6.00 + 1.00 + 1.00.
      expect(summary.dishCostTotal, const Money(600 + 100 + 100));
      // bought: 1 pack each = 20.00 + 15.00 + 70.00
      expect(summary.purchaseTotal, const Money.uah(105));
      expect(summary.dishCostTotal.kopecks < summary.purchaseTotal.kopecks, isTrue);
      expect(summary.hasMissingPrices, isFalse);
    });

    test('flags missing prices', () {
      final summary = summarizePeriod(
        plan: plan([entry('borscht', 2)]),
        range: DateRange.week(DateTime.utc(2026, 10, 14)),
        recipes: recipes,
        calculator: calc([]),
        shoppingBuilder: shop([]),
        cityId: kyiv,
      );
      expect(summary.hasMissingPrices, isTrue);
      expect(summary.dishCostTotal, Money.zero);
    });
  });
}
