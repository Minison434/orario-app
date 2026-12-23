import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s3.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/presentation/catalog/catalog_data.dart';
import 'package:my_app/features/recipes/presentation/catalog/recipe_list_card.dart';
import 'package:my_app/features/recipes/presentation/recipes_screen.dart';

Widget _app() => ProviderScope(
      overrides: [
        appConfigProvider
            .overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      ],
      child: const OrarioApp(),
    );

/// Opens the recipes tab and waits for the seed assets (real async IO).
Future<void> _openRecipes(WidgetTester tester) async {
  await tester.binding.setSurfaceSize(const Size(420, 1800));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(_app());
  await tester.pump(const Duration(milliseconds: 500));
  await tester.tap(find.text(S.recipes).last);
  await tester.pump();
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
  await tester.pump(const Duration(milliseconds: 500));
}

/// The real fonts: the test font is much wider and would wrap the lines.
Future<void> _loadFonts() async {
  for (final family in const ['Manrope', 'Unbounded']) {
    final bytes = File('assets/fonts/$family-Variable.ttf').readAsBytesSync();
    await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  }
}

/// The recipes screen alone, with the bundled data replaced by [seed].
Widget _screen(Future<SeedData> Function() seed) => ProviderScope(
      overrides: [baseSeedProvider.overrideWith((ref) => seed())],
      child: MaterialApp(theme: AppTheme.light(), home: const RecipesScreen()),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('recipes list shows demo price, search filters, detail opens',
      (tester) async {
    await _openRecipes(tester);

    expect(find.text('Борщ'), findsOneWidget);
    expect(find.textContaining(', ${SS3.demo}'), findsWidgets);

    await tester.enterText(find.byType(SearchBar), 'сирник');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Сирники'), findsOneWidget);
    expect(find.text('Борщ'), findsNothing);

    await tester.enterText(find.byType(SearchBar), 'zzzz');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(S.nothingFound), findsOneWidget);

    // Search by product; the list builds and prices only what is near the screen.
    await tester.binding.setSurfaceSize(const Size(420, 900));
    await tester.enterText(find.byType(SearchBar), 'сирник');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(SearchBar), 'буряк');
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Борщ'), findsOneWidget);
    expect(find.byType(RecipeListCard, skipOffstage: false).evaluate().length, lessThan(30));
    final container = ProviderScope.containerOf(tester.element(find.byType(RecipesScreen)));
    expect(container.read(catalogNumbersProvider).pricedCount, lessThan(60));
    await tester.binding.setSurfaceSize(const Size(420, 1800));

    await tester.enterText(find.byType(SearchBar), 'борщ');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Борщ'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(S.ingredients), findsOneWidget);
    expect(find.textContaining('грн ${S.perServing}'), findsOneWidget);

    // Same test on purpose: a second widget test in this file does not get
    // the asset-backed seed data in the fake async zone (test harness quirk).
    expect(find.text('300 г'), findsWidgets); // beet for 4 servings
    await tester.tap(find.byIcon(Icons.add_rounded));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('375 г'), findsWidgets); // beet for 5 servings

    // Only the first 5 of 10 ingredients show; "show more" opens the rest.
    expect(find.text('Цибуля'), findsOneWidget); // 5th
    expect(find.text('Лавровий лист'), findsNothing); // 10th
    await tester.tap(find.text(S.showMore(5)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Лавровий лист'), findsOneWidget);
    await tester.drag(find.text('Цибуля'), const Offset(0, -200));
    // the list grows with an animation, let it finish before the tap
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(S.showFewer));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Лавровий лист'), findsNothing);

    // On a phone the list starts in the upper half of the screen. The fonts are
    // loaded last: they would move things in the recipe checked above.
    await tester.tap(find.byType(BackButton));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(SearchBar), '');
    await tester.runAsync(_loadFonts);
    await tester.binding.setSurfaceSize(const Size(412, 915));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.getTopLeft(find.byType(RecipeListCard).first).dy, lessThan(915 / 2));
  });

  testWidgets('shows a skeleton while the data loads', (tester) async {
    final never = Completer<SeedData>();
    await tester.pumpWidget(_screen(() => never.future));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(SkeletonList), findsOneWidget);
    expect(find.byType(ErrorState), findsNothing);
  });

  testWidgets('shows an error with retry when the data fails', (tester) async {
    // An Exception on purpose: Riverpod retries it, the error must show anyway.
    await tester.pumpWidget(_screen(() async => throw Exception('no seed')));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ErrorState), findsOneWidget);
    expect(find.text(SCommon.retry), findsOneWidget);
    expect(find.byType(SkeletonList), findsNothing);
  });
}
