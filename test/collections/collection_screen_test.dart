import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/l10n/s_s10.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/collections/domain/recipe_collection.dart';
import 'package:my_app/features/collections/presentation/collection_screen.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/presentation/catalog/recipe_list_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/shot_data.dart';

const _key = 'recipe_collections_v1';

RecipeCollection _collection(String id, String name, List<String> ids) =>
    RecipeCollection(
      id: id,
      name: name,
      color: 2,
      icon: 'soup',
      recipeIds: ids,
      createdAt: DateTime(2026),
    );

void main() {
  SeedData? seed;

  Future<SeedData> load(WidgetTester tester) async =>
      seed ??= (await tester.runAsync(loadShotSeed))!;

  Future<List<String>> ids(WidgetTester tester) async =>
      [for (final r in (await load(tester)).recipes.take(3)) r.id];

  Future<String> title(WidgetTester tester, int i) async =>
      (await load(tester)).recipes[i].title;

  /// Opens [id] on top of a stub list, so that there is a screen to go back to.
  Future<void> pump(
    WidgetTester tester, {
    List<RecipeCollection> collections = const [],
    String id = 'c1',
    bool settle = true,
    double textScale = 1,
    Size size = const Size(412, 915),
  }) async {
    final data = await load(tester);
    SharedPreferences.setMockInitialValues({
      if (collections.isNotEmpty) _key: encodeCollections(collections),
    });
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    Widget stub(String text) => Scaffold(body: Center(child: Text(text)));
    final router = GoRouter(initialLocation: '/collections', routes: [
      GoRoute(path: '/collections', builder: (_, _) => stub('list stub')),
      GoRoute(
        path: '/collections/:id',
        builder: (_, state) =>
            CollectionScreen(collectionId: state.pathParameters['id']!),
      ),
      GoRoute(path: '/recipes', builder: (_, _) => stub('recipes stub')),
      GoRoute(path: '/recipes/:id', builder: (_, _) => stub('recipe stub')),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: baseShotOverrides(data),
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await tester.pumpAndSettle();
    router.push('/collections/$id');
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
  }

  Future<List<RecipeCollection>> stored() async {
    final prefs = await SharedPreferences.getInstance();
    return decodeCollections(prefs.getString(_key));
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> menu(WidgetTester tester, String item) async {
    await tap(tester, find.byTooltip(SS10.actions));
    await tap(tester, find.text(item));
  }

  testWidgets('shows a skeleton, then the cards', (tester) async {
    final three = await ids(tester);
    await pump(tester,
        collections: [_collection('c1', 'Свята', three)], settle: false);
    expect(find.byType(SkeletonList), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(RecipeListCard), findsNWidgets(3));
    expect(find.text(SS10.recipeCount(3)), findsOneWidget);
    await tap(tester, find.text(await title(tester, 0)));
    expect(find.text('recipe stub'), findsOneWidget);
  });

  testWidgets('a deleted recipe is skipped', (tester) async {
    final three = await ids(tester);
    await pump(tester, collections: [
      _collection('c1', 'Свята', [three[0], 'gone_recipe']),
    ]);
    expect(find.byType(RecipeListCard), findsOneWidget);
    expect(find.text(SS10.recipeCount(1)), findsOneWidget);
  });

  testWidgets('empty collection leads to the recipes', (tester) async {
    await pump(tester, collections: [
      _collection('c1', 'Свята', const ['gone_recipe']),
    ]);
    expect(find.text(SS10.addFromCatalog), findsOneWidget);
    await tap(tester, find.text(SS10.toRecipes));
    expect(find.text('recipes stub'), findsOneWidget);
  });

  testWidgets('unknown collection', (tester) async {
    await pump(tester, id: 'nope');
    expect(find.text(SS10.collectionNotFound), findsOneWidget);
    expect(find.byTooltip(SS10.actions), findsNothing);
    await tap(tester, find.text(SS10.toCollections));
    expect(find.text('list stub'), findsOneWidget);
  });

  testWidgets('the saved collection has no menu', (tester) async {
    await pump(tester, id: 'saved');
    expect(find.text(SS10.savedTitle), findsWidgets);
    expect(find.byTooltip(SS10.actions), findsNothing);
  });

  testWidgets('renames through the menu', (tester) async {
    await pump(tester, collections: [_collection('c1', 'Свята', const [])]);
    await menu(tester, SS10.edit);
    await tester.enterText(find.byType(TextField), 'Дітям');
    await tap(tester, find.widgetWithText(FilledButton, SS10.save));
    expect(find.text('Дітям'), findsWidgets);
    expect((await stored()).single.name, 'Дітям');
  });

  testWidgets('moves up and down around a hidden deleted id', (tester) async {
    final three = await ids(tester);
    await pump(tester, collections: [
      _collection('c1', 'Свята', [three[0], 'gone', three[1], three[2]]),
    ]);
    await menu(tester, SS10.reorder);
    IconButton button(String tooltip, int i) => tester.widget<IconButton>(find
        .ancestor(
          of: find.byTooltip(tooltip).at(i),
          matching: find.byType(IconButton),
        )
        .first);
    expect(button(SS10.moveUp, 0).onPressed, isNull);
    expect(button(SS10.moveDown, 2).onPressed, isNull);

    await tap(tester, find.byTooltip(SS10.moveDown).first);
    expect((await stored()).single.recipeIds,
        ['gone', three[1], three[0], three[2]]);
    await tap(tester, find.byTooltip(SS10.moveUp).at(1));
    expect((await stored()).single.recipeIds,
        ['gone', three[0], three[1], three[2]]);

    await tap(tester, find.widgetWithText(FilledButton, SS10.done));
    expect(find.byType(RecipeListCard), findsNWidgets(3));
  });

  testWidgets('system back leaves the ordering mode before the screen',
      (tester) async {
    final three = await ids(tester);
    await pump(tester, collections: [_collection('c1', 'Свята', three)]);
    await menu(tester, SS10.reorder);
    expect(find.widgetWithText(FilledButton, SS10.done), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CollectionScreen), findsOneWidget);
    expect(find.widgetWithText(FilledButton, SS10.done), findsNothing);
    expect(find.byTooltip(SS10.actions), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('list stub'), findsOneWidget);
  });

  testWidgets('drag and drop changes the order', (tester) async {
    final three = await ids(tester);
    await pump(tester, collections: [_collection('c1', 'Свята', three)]);
    await menu(tester, SS10.reorder);
    final handles = find.byIcon(Icons.drag_handle_rounded);
    final step =
        tester.getCenter(handles.at(1)).dy - tester.getCenter(handles.at(0)).dy;
    final gesture = await tester.startGesture(tester.getCenter(handles.first));
    await tester.pump(const Duration(milliseconds: 100));
    for (var i = 0; i < 10; i++) {
      await gesture.moveBy(Offset(0, step * 1.1 / 10));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await gesture.up();
    await tester.pumpAndSettle();
    expect(
        (await stored()).single.recipeIds, [three[1], three[0], three[2]]);
  });

  testWidgets('removing a recipe can be undone', (tester) async {
    final three = await ids(tester);
    await pump(tester, collections: [_collection('c1', 'Свята', three)]);
    await menu(tester, SS10.reorder);
    await tap(tester, find.byTooltip(SS10.removeFrom).at(1));
    expect((await stored()).single.recipeIds, [three[0], three[2]]);
    await tap(tester, find.text(SS10.undo));
    expect((await stored()).single.recipeIds, three);
  });

  testWidgets('the snackbar with undo goes away by itself', (tester) async {
    final three = await ids(tester);
    await pump(tester, collections: [_collection('c1', 'Свята', three)]);
    await menu(tester, SS10.reorder);
    await tap(tester, find.byTooltip(SS10.removeFrom).first);
    expect(find.byType(SnackBar), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgets('deleting can be undone after the screen is gone',
      (tester) async {
    final three = await ids(tester);
    await pump(tester, collections: [
      _collection('c0', 'Перша', const []),
      _collection('c1', 'Свята', [three[0], 'gone', three[1], three[2]]),
      _collection('c2', 'Остання', const []),
    ]);
    await menu(tester, SS10.delete);
    await tap(tester, find.widgetWithText(FilledButton, SS10.delete));
    expect(find.text('list stub'), findsOneWidget);
    expect(find.byType(CollectionScreen), findsNothing);
    expect(find.text(SS10.deleted), findsOneWidget);
    expect([for (final c in await stored()) c.name], ['Перша', 'Остання']);

    await tap(tester, find.text(SS10.undo));
    final all = await stored();
    expect([for (final c in all) c.name], ['Перша', 'Свята', 'Остання']);
    final back = all[1];
    expect((back.color, back.icon), (2, 'soup'));
    expect(back.recipeIds, [three[0], 'gone', three[1], three[2]]);
  });

  testWidgets('no overflow at width 320 and large text', (tester) async {
    final three = await ids(tester);
    await pump(
      tester,
      textScale: 2,
      size: const Size(320, 640),
      collections: [
        _collection('c1', 'Дуже довга назва колекції на всі свята', three),
      ],
    );
    expect(tester.takeException(), isNull);
    await menu(tester, SS10.reorder);
    expect(find.widgetWithText(FilledButton, SS10.done), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
