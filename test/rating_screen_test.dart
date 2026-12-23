import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/ratings/data/ratings_repository.dart';
import 'package:my_app/features/recipes/presentation/catalog/recipe_list_card.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settleMenu(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('rate a dish, see it in the list, sort by rating', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider
            .overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      ],
      child: const OrarioApp(),
    ));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(S.recipes).last);
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 500));

    // Open a dish further down the list and rate it with 5 stars.
    await tester.enterText(find.byType(SearchBar), 'сирник');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text('Сирники'));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.text(S.yourRating), findsOneWidget);
    // The rating is at the end of the page: scroll it into view.
    await Scrollable.ensureVisible(tester.element(find.byTooltip(S.rateTooltip(5))), alignment: 0.5);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.byTooltip(S.rateTooltip(5)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byIcon(Icons.star_rounded), findsNWidgets(5));

    // Tapping the same star again clears the rating.
    await tester.tap(find.byTooltip(S.rateTooltip(5)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byIcon(Icons.star_rounded), findsNothing);

    // Rate 4 and go back to the list.
    await tester.tap(find.byTooltip(S.rateTooltip(4)));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 500));
    GoRouter.of(tester.element(find.byType(Scaffold).last)).pop();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.enterText(find.byType(SearchBar), '');
    await tester.pump(const Duration(milliseconds: 500));
    // Sorting by rating puts the rated dish first.
    await tester.tap(find.byTooltip(S.sortMenu));
    await _settleMenu(tester);
    await tester.tap(find.text(S.sortRating));
    await tester.pump(const Duration(milliseconds: 500));
    final container = ProviderScope.containerOf(tester.element(find.byType(SearchBar)));
    expect(container.read(ratingsProvider).value?['syrnyky'], 4);
    expect(
      find.descendant(of: find.byType(RecipeListCard).first, matching: find.text('Сирники')),
      findsOneWidget,
    );
  });
}
