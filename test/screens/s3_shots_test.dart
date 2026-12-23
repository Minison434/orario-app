// Screenshots of the recipes catalog.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s3.dart';
import 'package:my_app/features/collections/domain/recipe_collection.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/presentation/catalog/category_grid.dart';

import 'shot_data.dart';
import 'shot_kit.dart';

/// Scrolls the page until [finder] stands near the top of the screen.
Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  await tester.scrollUntilVisible(finder, 200, scrollable: find.byType(Scrollable).first);
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.15);
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _scrollToCards(WidgetTester tester) =>
    _scrollTo(tester, find.textContaining(SS3.allRecipes(0).split(' · ').first));

/// Two collections, so their line shows, saved recipes and an allergen for the
/// warnings and the hidden line. Given as stored values: nothing to await in a test.
Map<String, Object> _catalogPrefs() {
  var collections = const <RecipeCollection>[];
  for (final (id, name, recipes) in [
    ('col_1', 'На вихідні', ['borscht', 'syrnyky']),
    ('col_2', 'Швидкі вечері', ['syrnyky']),
  ]) {
    collections = (createCollection(
      collections,
      id: id,
      name: name,
      createdAt: shotToday,
    ) as CollectionOk)
        .collections;
    for (final recipe in recipes) {
      collections = (addRecipe(collections, id, recipe) as CollectionOk).collections;
    }
  }
  return {
    'recipe_collections_v1': encodeCollections(collections),
    'saved_recipes_v1': '["borscht"]',
    'food_prefs_v1': '{"allergens":["gluten"]}',
  };
}

Future<void> _search(WidgetTester tester, String query) =>
    tester.enterText(find.byType(SearchBar), query);

/// [screenShot] of the recipes tab.
void _shot(
  String name, {
  List<Override> overrides = const [],
  Map<String, Object>? prefs,
  double textScale = 1.0,
  Size size = const Size(412, 915),
  Future<void> Function(WidgetTester tester, ProviderContainer container)? prepare,
  String? landing,
}) =>
    screenShot(name,
        route: '/recipes',
        landing: landing,
        overrides: overrides,
        prefs: prefs,
        textScale: textScale,
        size: size,
        prepare: prepare);

void main() {
  _shot('s3_catalog', prefs: _catalogPrefs());
  _shot('s3_categories', prepare: (tester, container) async {
    final toggle = find.byKey(const ValueKey('all_categories'));
    await _scrollTo(tester, toggle);
    await tester.tap(toggle);
    await tester.pump(const Duration(milliseconds: 500));
  });
  _shot('s3_filters', prepare: (tester, container) async {
    final more = find.byKey(const ValueKey('quick_more'));
    await tester.ensureVisible(more);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(more);
    await tester.pump(const Duration(milliseconds: 500));
  });
  _shot('s3_cards',
      prefs: _catalogPrefs(),
      prepare: (tester, container) => _scrollToCards(tester));
  _shot('s3_category', landing: '/recipes/category/breakfast', prepare: (tester, container) async {
    final tile = find
        .descendant(of: find.byType(CategoryGrid), matching: find.byType(InkWell))
        .first;
    await _scrollTo(tester, tile);
    await tester.tap(tile);
  });
  _shot('s3_search',
      prepare: (tester, container) => _search(tester, 'буряк'));
  _shot('s3_nothing',
      prepare: (tester, container) => _search(tester, 'zzqxw'));
  _shot('s3_loading', overrides: [
    baseSeedProvider.overrideWith((ref) => Completer<SeedData>().future),
  ]);
  // An Error, not an Exception: Riverpod does not retry it, so no timer stays pending.
  _shot('s3_error', overrides: [
    baseSeedProvider.overrideWith((ref) => throw StateError('no seed')),
  ]);
  _shot('s3_wide',
      size: const Size(700, 915),
      prepare: (tester, container) => _scrollToCards(tester));
  _shot('s3_large', textScale: 1.3);
}
