import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/presentation/cover/cover_spec.dart';
import 'package:my_app/features/recipes/presentation/cover/ingredient_colors.dart';

void main() {
  final recipes = parseRecipes(File('assets/seed/recipes.json').readAsStringSync());
  Recipe byId(String id) => recipes.singleWhere((r) => r.id == id);

  test('every seed recipe gets a vessel and at least two fill colours', () {
    for (final r in recipes) {
      final spec = coverSpecFor(r);
      expect(CoverVessel.values, contains(spec.vessel), reason: r.id);
      expect(spec.fillColors.length, greaterThanOrEqualTo(2), reason: r.id);
    }
  });

  test('the same recipe always gives the same cover', () {
    final again = parseRecipes(File('assets/seed/recipes.json').readAsStringSync());
    for (var i = 0; i < recipes.length; i++) {
      final a = coverSpecFor(recipes[i]), b = coverSpecFor(again[i]);
      expect(a, b, reason: recipes[i].id);
      expect(a.hashCode, b.hashCode, reason: recipes[i].id);
    }
  });

  test('the hash does not depend on the run', () {
    expect(stableHash(''), 0x811C9DC5);
    expect(stableHash('a'), 0xE40C292C);
  });

  test('the main dishes get their own composition', () {
    const expected = {
      'borscht': DishArchetype.clearSoup,
      'pumpkin_soup': DishArchetype.creamSoup,
      'greek_salad': DishArchetype.choppedSalad,
      'syrnyky': DishArchetype.thickPancakes,
      'pork_pilaf': DishArchetype.grains,
      'cheese_omelette': DishArchetype.omelette,
      'pasta_tomato': DishArchetype.pasta,
      'charlotte': DishArchetype.pie,
    };
    for (final e in expected.entries) {
      expect(coverSpecFor(byId(e.key)).archetype, e.value, reason: e.key);
    }
  });

  test('every product of the catalogue has a colour', () {
    final ids = [
      for (final i in jsonDecode(File('assets/seed/ingredients.json').readAsStringSync()) as List<dynamic>)
        (i as Map<String, dynamic>)['id'] as String,
    ];
    expect([for (final id in ids) if (!ingredientLooks.containsKey(id)) id], isEmpty);
  });

  test('works without ingredients and with an unknown product', () {
    const empty = Recipe(id: 'own_1', title: 'Щось своє', servings: 2, minutes: 10, ingredients: [], steps: []);
    final unknown = Recipe(
      id: 'own_2',
      title: 'Щось нове',
      servings: 2,
      minutes: 10,
      ingredients: [RecipeIngredient(ingredientId: 'custom_x', quantity: Quantity.of(100, Unit.g))],
      steps: const [],
    );
    for (final r in [empty, unknown]) {
      expect(coverSpecFor(r).fillColors.length, greaterThanOrEqualTo(2), reason: r.id);
    }
  });

  test('a prop stands beside the dish only for a product of the recipe', () {
    for (final r in recipes) {
      final prop = coverSpecFor(r).prop;
      if (prop == null) continue;
      final ids = {for (final i in r.ingredients) i.ingredientId};
      expect(propProducts[prop]!.intersection(ids), isNotEmpty, reason: '${r.id}: ${prop.name}');
    }
  });

  test('a soup and anything but a drink get a fitting vessel in the picture', () {
    Recipe own(String id, String title, OwnVessel vessel) => Recipe(
        id: id, title: title, servings: 2, minutes: 10, ingredients: const [], steps: const [], vessel: vessel);
    for (final v in [OwnVessel.plate, OwnVessel.board, OwnVessel.glass]) {
      for (final title in ['Мій суп', 'Крем-суп']) {
        final recipe = own('own_soup', title, v);
        expect(coverSpecFor(recipe).vessel, CoverVessel.bowl, reason: '$title ${v.name}');
        expect(recipe.vessel, v);
      }
    }
    expect(coverSpecFor(own('own_stew', 'Рагу', OwnVessel.glass)).vessel, CoverVessel.bowl);
    expect(coverSpecFor(own('own_stew', 'Рагу', OwnVessel.plate)).vessel, CoverVessel.plate);
    expect(coverSpecFor(own('own_drink', 'Смузі', OwnVessel.glass)).vessel, CoverVessel.glass);
  });

  Recipe made(String title, List<String> products) => Recipe(
        id: 'own_made',
        title: title,
        servings: 2,
        minutes: 10,
        categories: const [RecipeCategory.desserts],
        ingredients: [for (final id in products) RecipeIngredient(ingredientId: id, quantity: Quantity.of(100, Unit.g))],
        steps: const [],
      );

  test('the same rules serve recipes of one\'s own', () {
    final own = {
      CoverVariant.pudding: made('Пудинг', ['milk', 'cocoa', 'cornstarch']),
      CoverVariant.balls: made('Трюфелі', ['cocoa', 'butter']),
      CoverVariant.kissel: made('Кисіль', ['jam', 'cornstarch']),
      CoverVariant.sorbet: made('Морозиво', ['banana']),
      CoverVariant.curd: made('Сирний десерт', ['cottage_cheese', 'banana']),
      CoverVariant.brownie: made('Брауні', ['egg', 'sugar']),
      CoverVariant.saucy: made('Шакшука', ['egg', 'tomato']),
    };
    for (final e in own.entries) {
      expect(coverSpecFor(e.value).variant, e.key, reason: e.value.title);
    }
    expect(coverSpecFor(made('Солодощі', ['cocoa', 'raisins'])).variant, CoverVariant.balls);
    expect(coverSpecFor(made('Солодощі', ['cocoa', 'raisins'])).vessel, CoverVessel.plate);
    expect(coverSpecFor(made('Десерт', ['cornstarch', 'milk', 'jam'])).variant, CoverVariant.standard);
  });

}
