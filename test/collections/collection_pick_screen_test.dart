import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s10.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/collections/domain/recipe_collection.dart';
import 'package:my_app/features/collections/presentation/collection_pick_screen.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/saved/data/saved_recipes.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/shot_data.dart';

const _key = 'recipe_collections_v1';

void main() {
  SeedData? seed;

  Future<SeedData> load(WidgetTester tester) async =>
      seed ??= (await tester.runAsync(loadShotSeed))!;

  Future<void> pump(
    WidgetTester tester,
    String? recipeId, {
    bool settle = true,
    double textScale = 1,
    Size size = const Size(412, 915),
  }) async {
    final data = await load(tester);
    SharedPreferences.setMockInitialValues({
      _key: encodeCollections([
        RecipeCollection(
          id: 'c1',
          name: 'Свята',
          color: 1,
          icon: 'star',
          recipeIds: const [],
          createdAt: DateTime(2026),
        ),
      ]),
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(ProviderScope(
      overrides: baseShotOverrides(data),
      child: MaterialApp(
        theme: AppTheme.light(),
        home: CollectionPickScreen(recipeId: recipeId),
      ),
    ));
    if (settle) await tester.pumpAndSettle();
  }

  Future<List<RecipeCollection>> stored() async {
    final prefs = await SharedPreferences.getInstance();
    return decodeCollections(prefs.getString(_key));
  }

  bool checked(WidgetTester tester, String name) => tester
      .widget<CheckboxListTile>(find.widgetWithText(CheckboxListTile, name))
      .value!;

  testWidgets('shows a skeleton while loading', (tester) async {
    await pump(tester, 'x', settle: false);
    expect(find.byType(SkeletonList), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('toggles membership in a collection and in saved', (tester) async {
    final recipe = (await load(tester)).recipes.first;
    await pump(tester, recipe.id);
    expect(find.text(recipe.title), findsWidgets);

    await tester.tap(find.text('Свята'));
    await tester.pumpAndSettle();
    expect(checked(tester, 'Свята'), isTrue);
    expect((await stored()).single.recipeIds, [recipe.id]);
    await tester.tap(find.text('Свята'));
    await tester.pumpAndSettle();
    expect((await stored()).single.recipeIds, isEmpty);

    await tester.tap(find.text(SS10.savedTitle));
    await tester.pumpAndSettle();
    expect(checked(tester, SS10.savedTitle), isTrue);
    final prefs = await SharedPreferences.getInstance();
    expect(parseSaved(prefs.getString('saved_recipes_v1')), [recipe.id]);
    await tester.tap(find.text(SS10.savedTitle));
    await tester.pumpAndSettle();
    expect(checked(tester, SS10.savedTitle), isFalse);
  });

  testWidgets('the new-collection row does not name the whole card', (tester) async {
    final semantics = tester.ensureSemantics();
    final recipe = (await load(tester)).recipes.first;
    await pump(tester, recipe.id);

    Rect bounds(String label) {
      final node = tester.getSemantics(find.text(label));
      var rect = node.rect;
      for (SemanticsNode? n = node; n != null; n = n.parent) {
        if (n.transform != null) rect = MatrixUtils.transformRect(n.transform!, rect);
      }
      return rect;
    }

    expect(bounds(SS10.newCollection).overlaps(bounds(SS10.savedTitle)), isFalse);
    semantics.dispose();
  });

  testWidgets('a new collection gets the recipe', (tester) async {
    final recipe = (await load(tester)).recipes.first;
    await pump(tester, recipe.id);
    await tester.tap(find.text(SS10.newCollection));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Дітям');
    await tester.tap(find.widgetWithText(FilledButton, SS10.create));
    await tester.pumpAndSettle();
    expect(checked(tester, 'Дітям'), isTrue);
    final made = (await stored()).last;
    expect(made.name, 'Дітям');
    expect(made.recipeIds, [recipe.id]);
  });

  testWidgets('unknown recipe', (tester) async {
    await pump(tester, 'no_such_recipe');
    expect(find.text(SS10.recipeNotFound), findsOneWidget);
    expect(find.widgetWithText(FilledButton, SS10.back), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsNothing);
  });

  testWidgets('no recipe at all', (tester) async {
    await pump(tester, null);
    expect(find.text(SS10.recipeNotFound), findsOneWidget);
  });

  testWidgets('no overflow at width 320 and large text', (tester) async {
    final recipe = (await load(tester)).recipes.first;
    await pump(tester, recipe.id, textScale: 2, size: const Size(320, 640));
    expect(tester.takeException(), isNull);
  });
}
