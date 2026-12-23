import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/l10n/s_r1.dart';
import 'package:my_app/core/l10n/s_s10.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/collections/domain/recipe_collection.dart';
import 'package:my_app/features/collections/presentation/collections_screen.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/shot_data.dart';

const _key = 'recipe_collections_v1';

RecipeCollection _collection(String name, List<String> ids) => RecipeCollection(
      id: 'c_$name',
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

  Future<void> pump(
    WidgetTester tester, {
    List<RecipeCollection> collections = const [],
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

    final router = GoRouter(initialLocation: '/collections', routes: [
      GoRoute(
        path: '/collections',
        builder: (_, _) => const CollectionsScreen(),
      ),
      GoRoute(
        path: '/collections/:id',
        builder: (_, state) => Text('opened ${state.pathParameters['id']}'),
      ),
    ]);
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: baseShotOverrides(data),
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    if (settle) await tester.pumpAndSettle();
  }

  Future<void> submit(WidgetTester tester, String name) async {
    await tester.enterText(find.byType(TextField), name);
    await tester.tap(find.widgetWithText(FilledButton, SS10.create));
    await tester.pumpAndSettle();
  }

  Future<void> openForm(WidgetTester tester) async {
    await tester.tap(find.text(SS10.newCollection).first);
    await tester.pumpAndSettle();
  }

  test('recipe count uses Ukrainian plurals', () {
    expect(SS10.recipeCount(0), '0 рецептів');
    expect(SS10.recipeCount(1), '1 рецепт');
    expect(SS10.recipeCount(3), '3 рецепти');
    expect(SS10.recipeCount(11), '11 рецептів');
    expect(SS10.recipeCount(21), '21 рецепт');
    expect(SS10.recipeCount(112), '112 рецептів');
  });

  testWidgets('shows a skeleton while loading', (tester) async {
    await pump(tester, settle: false);
    expect(find.byType(SkeletonList), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.byType(SkeletonList), findsNothing);
  });

  testWidgets('saved tile is first, then the new tile, then own ones',
      (tester) async {
    await pump(tester, collections: [_collection('Свята', const [])]);
    final saved = tester.getTopLeft(find.text(SS10.savedTitle));
    final added = tester.getTopLeft(find.text(SS10.newCollection));
    final own = tester.getTopLeft(find.text('Свята'));
    expect(saved.dx, lessThan(added.dx));
    expect(own.dy, greaterThan(saved.dy));
    expect(find.byType(EmptyState), findsNothing);

    await tester.tap(find.text(SS10.savedTitle));
    await tester.pumpAndSettle();
    expect(find.text('opened saved'), findsOneWidget);
  });

  testWidgets('empty state has one button and no new tile', (tester) async {
    await pump(tester);
    expect(find.text(SS10.savedTitle), findsOneWidget);
    expect(find.text(SS10.emptyTitle), findsOneWidget);
    expect(find.text(SS10.emptyMessage), findsOneWidget);
    expect(find.text(SS10.newCollection), findsOneWidget);
    expect(find.widgetWithText(FilledButton, SS10.newCollection), findsOneWidget);
  });

  testWidgets('creates a collection from the screen', (tester) async {
    await pump(tester);
    await openForm(tester);
    await tester.tap(find.byTooltip(SS10.colorNames[3]));
    await tester.tap(find.byTooltip(SS10.iconName('cake')));
    await submit(tester, ' Дітям ');
    expect(find.byType(TextField), findsNothing);
    expect(find.text('Дітям'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final made = decodeCollections(prefs.getString(_key)).single;
    expect((made.color, made.icon), (3, 'cake'));
  });

  testWidgets('shows each refusal under the field and clears it on typing',
      (tester) async {
    await pump(tester, collections: [_collection('Свята', const [])]);
    await openForm(tester);
    await submit(tester, '  ');
    expect(find.text(SS10.emptyName), findsOneWidget);
    await submit(tester, 'а' * 41);
    expect(find.text(SS10.nameTooLong), findsOneWidget);
    await submit(tester, 'свята');
    expect(find.text(SS10.duplicateName), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'свята 2');
    await tester.pumpAndSettle();
    expect(find.text(SS10.duplicateName), findsNothing);
  });

  testWidgets('a deleted recipe is not counted', (tester) async {
    final data = await load(tester);
    await pump(tester, collections: [
      _collection('Свята', [data.recipes.first.id, 'gone_recipe']),
    ]);
    expect(find.text(SS10.recipeCount(1)), findsOneWidget);
    expect(find.text(SS10.recipeCount(2)), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('no overflow at width 320 and large text', (tester) async {
    final data = await load(tester);
    await pump(
      tester,
      textScale: 2,
      size: const Size(320, 640),
      collections: [
        _collection('Дуже довга назва колекції на всі свята',
            [for (final r in data.recipes.take(5)) r.id]),
      ],
    );
    expect(find.text(SR1.collections), findsWidgets);
    await tester.scrollUntilVisible(
      find.text(SS10.newCollection),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.ensureVisible(find.text(SS10.newCollection));
    await tester.pumpAndSettle();
    await tester.tap(find.text(SS10.newCollection));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsOneWidget);
    await submit(tester, '');
    expect(tester.takeException(), isNull);
  });
}
