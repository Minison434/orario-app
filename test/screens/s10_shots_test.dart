import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s10.dart';
import 'package:my_app/features/collections/domain/recipe_collection.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';

import 'shot_data.dart';
import 'shot_kit.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Prefs are needed when a picture is registered, so the ids are read at once.
  final seed = SeedData(
    ingredients: const {},
    recipes:
        parseRecipes(File('assets/seed/recipes.json').readAsStringSync()),
    prices: const [],
  );
  final ids = [for (final r in seed.recipes) r.id];

  RecipeCollection collection(int n, String name, String icon, int count) =>
      RecipeCollection(
        id: 'col_$n',
        name: name,
        color: n,
        icon: icon,
        recipeIds: ids.skip(n * 5).take(count).toList(),
        createdAt: DateTime(2026, 10, n + 1),
      );

  final filled = <String, Object>{
    ...shotPrefs(seed, full: true),
    'recipe_collections_v1': encodeCollections([
      collection(0, 'На свята', 'cake', 0),
      collection(1, 'Дітям', 'star', 1),
      collection(2, 'Швидкі вечері', 'fire', 2),
      collection(3, 'Супи на тиждень', 'soup', 3),
      collection(4, 'Сніданки', 'breakfast', 5),
    ]),
  };

  final collectionShots = <String, Object>{
    ...shotPrefs(seed, full: true),
    'recipe_collections_v1': encodeCollections([
      collection(0, 'На свята', 'cake', 0),
      collection(1, 'Вечеря на двох', 'heart', 4),
    ]),
  };

  screenShot('s10_collection',
      route: '/collections/col_1', prefs: collectionShots);
  screenShot('s10_collection_empty',
      route: '/collections/col_0', prefs: collectionShots);
  screenShot(
    's10_collection_order',
    route: '/collections/col_1',
    prefs: collectionShots,
    prepare: (tester, container) async {
      await tester.tap(find.byTooltip(SS10.actions));
      await settleShot(tester, screen: 's10_collection_order');
      await tester.tap(find.text(SS10.reorder));
    },
  );

  screenShot('s10_list', route: '/collections', prefs: filled);
  screenShot('s10_list_empty',
      route: '/collections', prefs: shotPrefs(seed, full: true));
  screenShot('s10_list_big',
      route: '/collections', prefs: filled, textScale: 1.3);
  screenShot('s10_pick',
      route: '/collections/pick?recipe=${ids.first}', prefs: filled);
  screenShot(
    's10_name_error',
    route: '/collections',
    prefs: filled,
    prepare: (tester, container) async {
      await tester.tap(find.text(SS10.newCollection));
      await settleShot(tester, screen: 's10_name_error');
      await tester.enterText(find.byType(TextField), 'Дітям');
      await tester.tap(find.widgetWithText(FilledButton, SS10.create));
    },
  );
}
