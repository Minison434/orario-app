import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> tapChip(WidgetTester tester, String label) async {
  final chip = find.widgetWithText(FilterChip, label);
  await tester.ensureVisible(chip);
  await tester.pump();
  await tester.tap(chip);
  await settle(tester);
}

Future<void> toggleFilters(WidgetTester tester) async {
  await tester.tap(find.byKey(const ValueKey('picker_filters')));
  await settle(tester);
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('dish picker: for the meal, recent, liked, all and by category', (tester) async {
    SharedPreferences.setMockInitialValues({
      // Oatmeal was planned before; borscht is rated 5 stars.
      'meal_plan_v1': '[{"date":"2026-10-12","meal":"breakfast","recipe":"oatmeal_apple","portions":2}]',
      'rating_borscht': 5,
    });
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: const OrarioApp(),
    ));
    await settle(tester);

    // Plan tab, day view, "Add" for breakfast.
    await tester.tap(find.text(S.planner).last);
    await settle(tester);
    await tester.tap(find.text(S.periodDay));
    await settle(tester);
    await tester.tap(find.text(SS2.addBreakfast));
    await settle(tester);

    // Opened for breakfast: a breakfast dish yes, soup no.
    expect(find.text(S.pickerForMeal(S.breakfast)), findsOneWidget);
    expect(find.text('Омлет із сиром'), findsOneWidget);
    expect(find.text('Борщ'), findsNothing);

    // Recently planned, from under the filters; the button names the choice.
    await toggleFilters(tester);
    await tapChip(tester, S.pickerRecent);
    expect(find.text('${SS2.filters} · ${S.pickerRecent}'), findsOneWidget);
    expect(find.text('Вівсянка з яблуком'), findsOneWidget);
    expect(find.text('Омлет із сиром'), findsNothing);

    // Liked (4 stars and more).
    await tapChip(tester, S.pickerFavorites);
    expect(find.text('Борщ'), findsOneWidget);
    expect(find.text('Вівсянка з яблуком'), findsNothing);

    // All dishes narrowed by a category: only soups.
    await tapChip(tester, S.pickerAll);
    await tapChip(tester, 'Супи');
    expect(find.text('${SS2.filters} · ${S.pickerAll} · Супи'), findsOneWidget);
    expect(find.text('Борщ'), findsOneWidget);
    expect(find.text('Омлет із сиром'), findsNothing);

    // Search inside the result.
    await tester.enterText(find.byType(TextField), 'zzzz');
    await settle(tester);
    expect(find.text(S.nothingFound), findsOneWidget);

    // A second tap takes the category off; nothing saved yet.
    await tester.enterText(find.byType(TextField), '');
    await settle(tester);
    await tapChip(tester, 'Супи');
    expect(find.text('${SS2.filters} · ${S.pickerAll}'), findsOneWidget);
    await toggleFilters(tester);
    await tapChip(tester, SS2.wantToCook);
    expect(find.text(SS2.pickerNoSaved), findsOneWidget);
  });
}
