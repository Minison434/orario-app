import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/nutrition/domain/nutrition_calculator.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/period_summary.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';

import 'domain/fixtures.dart';

// Same dish as the fixture "borscht" (fully priced), but with lines that were not read.
final _unreadBorscht = Recipe(
  id: 'borscht',
  title: 'Борщ',
  servings: 4,
  minutes: 60,
  ingredients: borscht.ingredients,
  steps: const ['Зварити.'],
  hasUnreadLines: true,
);

final _book = PriceBook([
  price('beet', const Money.uah(20), Quantity.of(1, Unit.kg)),
  price('onion', const Money.uah(15), Quantity.of(1, Unit.kg)),
  price('oil', const Money.uah(70), Quantity.of(1, Unit.l)),
]);

final _calc = CostCalculator(priceBook: _book, ingredients: ingredients);

final _day = DateTime.utc(2026, 10, 12);

// Energy and macros for a salad made of beet and onion only.
const _beetN = Ingredient(
  id: 'beet',
  name: 'Буряк',
  aisle: Aisle.produce,
  kcalPer100g: 40,
  proteinPer100g: 1.5,
  fatPer100g: 0.2,
  carbsPer100g: 9,
);
const _onionN = Ingredient(
  id: 'onion',
  name: 'Цибуля',
  aisle: Aisle.produce,
  kcalPer100g: 40,
  proteinPer100g: 1.1,
  fatPer100g: 0.1,
  carbsPer100g: 9.3,
);

Recipe _salad({required bool unread}) => Recipe(
      id: 'salad',
      title: 'Салат',
      servings: 2,
      minutes: 10,
      ingredients: [
        RecipeIngredient(ingredientId: 'beet', quantity: Quantity.of(300, Unit.g)),
        RecipeIngredient(ingredientId: 'onion', quantity: Quantity.of(100, Unit.g)),
      ],
      steps: const ['Нарізати.'],
      hasUnreadLines: unread,
    );

void main() {
  group('unread recipe lines', () {
    test('dish cost is incomplete, the sum stays the same', () {
      final flagged = _calc.dishCost(_unreadBorscht, portions: 4, cityId: kyiv);
      final plain = _calc.dishCost(borscht, portions: 4, cityId: kyiv);

      expect(plain.isComplete, isTrue);
      expect(flagged.isComplete, isFalse);
      expect(flagged.totalUsed, plain.totalUsed);
    });

    test('nutrition is incomplete, the energy stays the same', () {
      final calc = NutritionCalculator(ingredients: {_beetN.id: _beetN, _onionN.id: _onionN});
      final flagged = calc.recipe(_salad(unread: true), portions: 2);
      final plain = calc.recipe(_salad(unread: false), portions: 2);

      expect(plain.isComplete, isTrue);
      expect(plain.hasCompleteMacros, isTrue);
      expect(flagged.isComplete, isFalse);
      expect(flagged.hasCompleteMacros, isFalse);
      expect(flagged.totalKcal, plain.totalKcal);
    });

    test('period summary: missing prices, the day is incomplete, the purchase sum is unchanged', () {
      final plan = MealPlan([
        PlanEntry(date: _day, meal: MealType.dinner, recipeId: 'borscht', portions: 4),
      ]);
      PeriodSummary run(Recipe r) => summarizePeriod(
            plan: plan,
            range: DateRange.week(_day),
            recipes: {r.id: r},
            calculator: _calc,
            shoppingBuilder: ShoppingListBuilder(
              priceBook: _book,
              ingredients: ingredients,
              recipes: {r.id: r},
            ),
            cityId: kyiv,
          );

      final flagged = run(_unreadBorscht);
      final plain = run(borscht);

      expect(flagged.hasMissingPrices, isTrue);
      expect(flagged.incompleteDays, contains(_day));
      expect(flagged.purchaseTotal, plain.purchaseTotal);
    });

    test('shopping list built from an unread recipe has hasUnreadLines', () {
      final plan = MealPlan([
        PlanEntry(date: _day, meal: MealType.dinner, recipeId: 'borscht', portions: 4),
      ]);
      ShoppingList build(Recipe r) => ShoppingListBuilder(
            priceBook: _book,
            ingredients: ingredients,
            recipes: {r.id: r},
          ).build(plan, cityId: kyiv);

      expect(build(_unreadBorscht).hasUnreadLines, isTrue);
      expect(build(borscht).hasUnreadLines, isFalse);
    });
  });
}
