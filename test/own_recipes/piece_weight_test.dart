// ignore_for_file: avoid_print
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/nutrition/domain/nutrition_calculator.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/own_recipes/domain/recipe_text.dart';
import 'package:my_app/features/own_recipes/presentation/product_picker.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';

Ingredient _i(String id, int? gramsPerPiece) => Ingredient(
      id: id,
      name: id,
      aisle: Aisle.produce,
      kcalPer100g: 10,
      gramsPerPiece: gramsPerPiece,
    );

void main() {
  group('defaultUnitFor', () {
    test('pieces for products bought by count', () {
      for (final (id, grams) in [('potato', 120), ('onion', 100), ('carrot', 90), ('tomato', 120), ('apple', 170)]) {
        expect(defaultUnitFor(_i(id, grams)), Unit.pcs, reason: id);
      }
    });

    test('grams for products that keep grams although they have gramsPerPiece', () {
      for (final (id, grams) in [
        ('cabbage', 1500),
        ('chinese_cabbage', 800),
        ('cauliflower', 800),
        ('broccoli', 500),
        ('mushrooms', 20),
        ('chicken_fillet', 200),
        ('chicken_breast', 250),
        ('hake', 150),
        ('mozzarella', 125),
        ('herring', 300),
        ('radish', 15),
        ('pickled_cucumbers', 60),
      ]) {
        expect(defaultUnitFor(_i(id, grams)), Unit.g, reason: id);
      }
    });
  });

  // Real seed data from assets, read the same way as in test/domain/nutrition_test.dart.
  final ingredients = parseIngredients(File('assets/seed/ingredients.json').readAsStringSync());
  final prices = parseDemoPrices(
    File('assets/seed/prices_demo.csv').readAsStringSync(),
    observedAt: demoPricesDate,
  );
  final catalog = {for (final i in ingredients.values) i.id: i.name};
  final range = DateRange(DateTime(2026, 10, 12), DateTime(2026, 10, 18));

  group('own recipe with the real seed', () {
    test('phone borscht: 4 lines, cost and kcal are computed', () {
      const text = 'Тестовий борщик\nКартопля 3 шт\nБуряк 1 шт\nМорква 100 г\nЦибуля 1 шт';
      final imported = parseRecipeText(text, catalog);
      expect(imported.lines.length, 4);

      final recipe = OwnRecipe(
        id: 'own_1',
        title: 't',
        servings: 4,
        minutes: 30,
        lines: [
          for (final l in imported.lines)
            OwnLine(ingredientId: l.ingredientId!, amount: l.amount, unit: l.unit),
        ],
        steps: const ['x'],
      ).toRecipe();

      final cost = CostCalculator(priceBook: PriceBook(prices), ingredients: ingredients)
          .dishCost(recipe, portions: 4, cityId: 'kyiv');
      expect(cost.isComplete, isTrue);
      expect(cost.perServing.kopecks, greaterThanOrEqualTo(300));

      final nutrition = NutritionCalculator(ingredients: ingredients).recipe(recipe, portions: 4);
      expect(nutrition.isComplete, isTrue);
      expect(nutrition.perServingKcal, greaterThanOrEqualTo(100));

      print('PHONE ${cost.perServing.kopecks} ${nutrition.perServingKcal}');
    });

    test('two potato lines in the plan merge into one shopping item', () {
      final potatoCount = Recipe(
        id: 'p3',
        title: 'p3',
        servings: 1,
        minutes: 10,
        ingredients: [RecipeIngredient(ingredientId: 'potato', quantity: Quantity.of(3, Unit.pcs))],
        steps: const ['x'],
      );
      final potatoGrams = Recipe(
        id: 'p500',
        title: 'p500',
        servings: 1,
        minutes: 10,
        ingredients: [RecipeIngredient(ingredientId: 'potato', quantity: Quantity.of(500, Unit.g))],
        steps: const ['x'],
      );
      final plan = MealPlan([
        PlanEntry(date: DateTime(2026, 10, 12), meal: MealType.dinner, recipeId: 'p3', portions: 1),
        PlanEntry(date: DateTime(2026, 10, 12), meal: MealType.lunch, recipeId: 'p500', portions: 1),
      ]);

      final list = ShoppingListBuilder(
        priceBook: PriceBook(prices),
        ingredients: ingredients,
        recipes: {'p3': potatoCount, 'p500': potatoGrams},
      ).build(plan, cityId: 'kyiv', range: range);

      final potatoes = list.items.where((i) => i.ingredientId == 'potato').toList();
      expect(potatoes.length, 1);
      expect(potatoes.single.needed, const Quantity(860000, Dimension.mass));
    });

    test('bought marks: legacy-style and smaller quantities do not count', () {
      final potatoCount = Recipe(
        id: 'p3',
        title: 'p3',
        servings: 1,
        minutes: 10,
        ingredients: [RecipeIngredient(ingredientId: 'potato', quantity: Quantity.of(3, Unit.pcs))],
        steps: const ['x'],
      );
      final potatoGrams = Recipe(
        id: 'p500',
        title: 'p500',
        servings: 1,
        minutes: 10,
        ingredients: [RecipeIngredient(ingredientId: 'potato', quantity: Quantity.of(500, Unit.g))],
        steps: const ['x'],
      );
      final plan = MealPlan([
        PlanEntry(date: DateTime(2026, 10, 12), meal: MealType.dinner, recipeId: 'p3', portions: 1),
        PlanEntry(date: DateTime(2026, 10, 12), meal: MealType.lunch, recipeId: 'p500', portions: 1),
      ]);
      final list = ShoppingListBuilder(
        priceBook: PriceBook(prices),
        ingredients: ingredients,
        recipes: {'p3': potatoCount, 'p500': potatoGrams},
      ).build(plan, cityId: 'kyiv', range: range);
      final newItem = list.items.singleWhere((i) => i.ingredientId == 'potato');

      final oldItem = ShoppingItem(
        ingredientId: newItem.ingredientId,
        name: newItem.name,
        aisle: newItem.aisle,
        needed: const Quantity(3000, Dimension.count),
        issue: newItem.issue,
      );
      expect(isBought({itemKey(range, oldItem)}, range, newItem), isFalse);

      final smallItem = ShoppingItem(
        ingredientId: newItem.ingredientId,
        name: newItem.name,
        aisle: newItem.aisle,
        needed: const Quantity(500000, Dimension.mass),
        issue: newItem.issue,
      );
      expect(isBought({itemKey(range, smallItem)}, range, newItem), isFalse);

      expect(isBought({itemKey(range, newItem)}, range, newItem), isTrue);
    });

    test('catalog prices did not change', () {
      final recipes = parseRecipes(File('assets/seed/recipes.json').readAsStringSync());
      const kept = {'egg', 'lemon', 'sausages', 'lavash', 'baguette', 'burger_bun', 'tortilla', 'toast_bread'};
      final noPieces = {
        for (final i in ingredients.values)
          i.id: kept.contains(i.id)
              ? i
              : Ingredient(id: i.id, name: i.name, aisle: i.aisle, gramsPerLiter: i.gramsPerLiter),
      };
      final book = PriceBook(prices);
      for (final recipe in recipes) {
        final a = CostCalculator(priceBook: book, ingredients: ingredients)
            .dishCost(recipe, portions: recipe.servings, cityId: 'kyiv');
        final b = CostCalculator(priceBook: book, ingredients: noPieces)
            .dishCost(recipe, portions: recipe.servings, cityId: 'kyiv');
        expect(b.totalUsed.kopecks, a.totalUsed.kopecks, reason: recipe.id);
        expect(b.missingIngredientIds, a.missingIngredientIds, reason: recipe.id);
      }
    });
  });
}
