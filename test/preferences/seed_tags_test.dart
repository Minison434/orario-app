import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/preferences/domain/recipe_fit.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

String _read(String name) => File('assets/seed/$name').readAsStringSync();

void main() {
  final rawIngredients = (jsonDecode(_read('ingredients.json')) as List).cast<Map<String, dynamic>>();
  final rawRecipes = (jsonDecode(_read('recipes.json')) as List).cast<Map<String, dynamic>>();
  final ingredients = parseIngredients(_read('ingredients.json'));
  final recipes = parseRecipes(_read('recipes.json'));

  group('seed tags are complete', () {
    test('every ingredient has an explicit allergen decision (an empty list means none)', () {
      final undecided = [for (final i in rawIngredients) if (i['allergens'] is! List) i['id']];
      expect(undecided, isEmpty, reason: 'run tools/tag_seed.js after adding ingredients');
    });

    test('every recipe has an explicit equipment list', () {
      final undecided = [for (final r in rawRecipes) if (r['equipment'] is! List) r['id']];
      expect(undecided, isEmpty, reason: 'node tools/append_recipes.js adds it; or run tools/tag_seed.js');
    });

    test('a bad tag name is a data error', () {
      expect(
        () => parseIngredients('[{"id":"x","name":"X","aisle":"produce","allergens":["dust"]}]'),
        throwsFormatException,
      );
    });
  });

  group('allergen safety net (by product name)', () {
    // A product whose name points at an allergen must carry its tag, so a new
    // ingredient cannot silently be left untagged.
    final rules = <Allergen, RegExp>{
      Allergen.lactose: RegExp(r'молоко|сир |сир$|вершк|сметан|кефір|йогурт|моцарел|бринз|фета'),
      Allergen.eggs: RegExp(r'яйц|майонез'),
      Allergen.gluten: RegExp(r'борошно|хліб|макарон|булочк|лаваш|тортиль|манк|сухар|багет|лазань|вівсян|перлов'),
      Allergen.nuts: RegExp(r'горіх'),
      Allergen.seafood: RegExp(r'хек|тунец|оселедец|краб'),
      Allergen.pork: RegExp(r'свинин|бекон|шинк|сосиск|ковбас'),
      Allergen.soy: RegExp(r'соєв'),
      Allergen.mushrooms: RegExp(r'печериц|гриб'),
    };

    for (final entry in rules.entries) {
      test('${entry.key.name}: names that match carry the tag', () {
        final missing = [
          for (final i in ingredients.values)
            if (entry.value.hasMatch(i.name.toLowerCase()) && !i.allergens.contains(entry.key)) i.id,
        ];
        expect(missing, isEmpty);
      });
    }
  });

  group('real data spot checks', () {
    test('known products carry the right tags', () {
      expect(ingredients['egg']!.allergens, {Allergen.eggs});
      expect(ingredients['milk']!.allergens, {Allergen.lactose});
      expect(ingredients['walnuts']!.allergens, {Allergen.nuts});
      expect(ingredients['hake']!.allergens, {Allergen.seafood});
      expect(ingredients['pork']!.allergens, {Allergen.pork});
      expect(ingredients['mushrooms']!.allergens, {Allergen.mushrooms});
      expect(ingredients['soy_sauce']!.allergens, {Allergen.soy, Allergen.gluten});
      expect(ingredients['potato']!.allergens, isEmpty);
    });

    test('known dishes need the right equipment', () {
      Recipe r(String id) => recipes.firstWhere((x) => x.id == id);
      expect(r('borscht').equipment, isEmpty);
      expect(r('charlotte').equipment, {Equipment.oven});
      expect(r('pumpkin_soup').equipment, {Equipment.blender});
    });

    test('most dishes need only a stove', () {
      final plain = recipes.where((r) => r.equipment.isEmpty).length;
      expect(plain, greaterThan(recipes.length * 0.7));
    });

  });

  group('recipeFits', () {
    Recipe dish({Set<Equipment> equipment = const {}, List<String> ids = const ['egg']}) => Recipe(
          id: 'd',
          title: 'D',
          servings: 1,
          minutes: 10,
          ingredients: [
            for (final id in ids) RecipeIngredient(ingredientId: id, quantity: Quantity.of(1, Unit.pcs)),
          ],
          steps: const ['x'],
          equipment: equipment,
        );

    test('an avoided allergen hides the dish', () {
      expect(recipeFits(dish(), ingredients, const FoodPreferences()), isTrue);
      expect(recipeFits(dish(), ingredients, const FoodPreferences(allergens: {Allergen.eggs})), isFalse);
      expect(recipeFits(dish(), ingredients, const FoodPreferences(allergens: {Allergen.nuts})), isTrue);
    });

    test('missing equipment hides the dish; owning it brings it back', () {
      final oven = dish(equipment: {Equipment.oven});
      const bare = FoodPreferences(equipment: {});
      expect(recipeFits(oven, ingredients, const FoodPreferences()), isTrue, reason: 'all equipment by default');
      expect(recipeFits(oven, ingredients, bare), isFalse);
      expect(missingEquipment(oven, bare), {Equipment.oven});
      expect(recipeFits(oven, ingredients, const FoodPreferences(equipment: {Equipment.oven})), isTrue);
    });

    test('an unknown (own) product adds no allergens', () {
      final own = dish(ids: ['my_own_product']);
      expect(allergensOf(own, ingredients), isEmpty);
    });

    test('allergens add up over the ingredients', () {
      final d = dish(ids: ['milk', 'egg', 'walnuts']);
      expect(allergensOf(d, ingredients), {Allergen.lactose, Allergen.eggs, Allergen.nuts});
      expect(
        avoidedIn(d, ingredients, const FoodPreferences(allergens: {Allergen.eggs, Allergen.soy})),
        {Allergen.eggs},
      );
    });
  });

  test('Ingredient default has no allergens', () {
    const i = Ingredient(id: 'a', name: 'A', aisle: Aisle.other);
    expect(i.allergens, isEmpty);
  });
}
