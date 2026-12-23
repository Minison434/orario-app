import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s6.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('empty states offer one clear action', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev))],
      child: const OrarioApp(),
    ));
    await settle(tester);

    // Recipes: a search with no result offers "reset filters", which brings the list back.
    await tester.tap(find.text(S.recipes).last);
    await settle(tester);
    await tester.enterText(find.byType(SearchBar), 'zzzz');
    await settle(tester);
    expect(find.text(S.nothingFound), findsOneWidget);
    expect(find.text(S.resetFilters), findsOneWidget);
    await tester.tap(find.text(S.resetFilters));
    await settle(tester);
    expect(find.text(S.nothingFound), findsNothing);
    expect(find.text('Борщ'), findsOneWidget);
    // The search box is empty again.
    expect(tester.widget<SearchBar>(find.byType(SearchBar)).controller!.text, isEmpty);

    // Without a search or category the button is not shown even if nothing is found... (list is full here).
    expect(find.text(S.resetFilters), findsNothing);

    // Shopping: an empty list leads to the plan.
    await tester.tap(find.text(S.shopping).last);
    await settle(tester);
    expect(find.text(SS6.planEmptyTitle), findsOneWidget);
    await tester.tap(find.text(S.goToPlan));
    await settle(tester);
    expect(find.text(S.periodWeek), findsOneWidget); // the plan screen
    expect(find.text(SS6.planEmptyTitle), findsNothing);
  });
}
