import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/known_products.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/own_recipes/domain/recipe_text.dart';
import 'package:my_app/features/own_recipes/presentation/recipe_draft.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/preferences/domain/recipe_fit.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

String _read(String path) => File(path).readAsStringSync();

Map<String, String> _catalogNames() {
  final list = jsonDecode(_read('assets/seed/ingredients.json')) as List<dynamic>;
  return {for (final e in list) (e as Map<String, dynamic>)['id'] as String: e['name'] as String};
}

/// One own recipe with peanuts from the dictionary (no price).
OwnRecipe _peanutRecipe() => OwnRecipe(
      id: 'own_n',
      title: 'Тест',
      servings: 1,
      minutes: 5,
      lines: const [OwnLine(ingredientId: 'own_p_k_peanuts', amount: 100, unit: Unit.g)],
      steps: const ['Змішайте'],
      customs: const {'own_p_k_peanuts': 'Арахіс'},
    );

void main() {
  final known = KnownProducts.parse(_read('assets/seed/known_products.json'));

  group('known_products.json', () {
    test('parses; ids are unique and do not clash with ingredients.json', () {
      final raw = (jsonDecode(_read('assets/seed/known_products.json')) as Map<String, dynamic>)['products']
          as List<dynamic>;
      final ids = [for (final e in raw) (e as Map<String, dynamic>)['id'] as String];
      expect(known.products.length, ids.length);
      expect(ids.toSet().length, ids.length);
      expect(ids.toSet().intersection(_catalogNames().keys.toSet()), isEmpty);
    });

    test('every product has kcal, protein, fat and carbs', () {
      for (final p in known.products.values) {
        expect(p.kcalPer100g, isNotNull, reason: p.id);
        expect(p.proteinPer100g, isNotNull, reason: p.id);
        expect(p.fatPer100g, isNotNull, reason: p.id);
        expect(p.carbsPer100g, isNotNull, reason: p.id);
      }
    });

    test('allergens follow the names', () {
      const byName = {
        Allergen.nuts: ['арахіс', 'мигдал', "кеш'ю", 'фундук', 'фісташ', 'кедров'],
        Allergen.seafood: ['креветки', 'кальмари', 'мідії', 'лосось', 'форель', 'тріска', 'минтай'],
        Allergen.gluten: ['булгур', 'кус-кус'],
      };
      byName.forEach((allergen, words) {
        for (final p in known.products.values) {
          final name = p.name.toLowerCase();
          if (words.any(name.contains)) expect(p.allergens, contains(allergen), reason: p.name);
        }
      });
    });

    test('find: names, word forms and aliases', () {
      expect(known.find('гливи')?.id, 'oyster_mushrooms');
      expect(known.find('глив')?.id, 'oyster_mushrooms');
      expect(known.find('кукурудзяної крупи')?.id, 'corn_grits');
      expect(known.find('оливкової олії')?.id, 'olive_oil');
      expect(known.find('кокосового молока')?.id, 'coconut_milk');
      expect(known.find('білого шоколаду')?.id, 'white_chocolate');
      expect(known.find('рисового борошна')?.id, 'rice_flour');
      expect(known.find('шоколаду')?.id, 'chocolate');
      expect(known.find('шоколад')?.id, 'chocolate');
      expect(known.find('білий шоколад')?.id, 'white_chocolate');
      expect(known.find('чорний шоколад')?.id, 'dark_chocolate');
      expect(known.find('молочний шоколад')?.id, 'milk_chocolate');
      expect(known.find('шоколадне печиво')?.id, isNot('chocolate'));
      expect(known.find('шоколадна паста')?.id, 'chocolate_spread');
      expect(known.products['chocolate']?.allergens, containsAll([Allergen.lactose, Allergen.soy, Allergen.nuts]));
    });

    test('find: a part of a name is not enough, water is never a product', () {
      for (final w in ['соус', 'олії', 'молоко', 'паста', 'крупи', 'борошно', 'насіння', 'вода']) {
        expect(known.find(w), isNull, reason: w);
      }
    });

    test('a recipe text: a known product is an ingredient with its own id', () {
      final parsed = parseRecipeText('Тест\nІнгредієнти\n200 г глив\n1 ст. л. невідомоїштуки', _catalogNames());
      final draft = RecipeDraft.fromText(parsed, _catalogNames(), id: 'own_t', rawText: 'x', known: known);
      expect(draft.lines.first.id, 'own_p_k_oyster_mushrooms');
      expect(draft.lines.first.known, isTrue);
      expect(draft.lines.last.id.startsWith(customPrefix), isTrue);
      expect(draft.lines.last.known, isFalse);
    });

    test('nut allergy: the peanut product is refused only with the dictionary data', () {
      final recipe = _peanutRecipe();
      final prefs = FoodPreferences(allergens: {Allergen.nuts});
      final withDictionary = {for (final c in recipe.customIngredients()) c.id: known.enrich(c)};
      final withoutDictionary = {for (final c in recipe.customIngredients()) c.id: c};
      expect(recipeFits(recipe.toRecipe(), withDictionary, prefs), isFalse);
      expect(recipeFits(recipe.toRecipe(), withoutDictionary, prefs), isTrue);
    });

    test('seedDataProvider: an own recipe with a dictionary product gets its allergens', () async {
      SharedPreferences.setMockInitialValues({'own_recipes_v1': encodeOwnRecipes([_peanutRecipe()])});
      final c = ProviderContainer(overrides: [
        baseSeedProvider.overrideWith(
          (ref) async => SeedData(ingredients: const {}, recipes: const [], prices: const [], known: known),
        ),
      ]);
      addTearDown(c.dispose);
      final data = await c.read(seedDataProvider.future);
      expect(data.ingredients['own_p_k_peanuts']?.allergens, contains(Allergen.nuts));
    });
  });
}
