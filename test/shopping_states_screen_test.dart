import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s6.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await _settle(tester);
}

Future<void> _open(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      appConfigProvider.overrideWithValue(
        const AppConfig(flavor: Flavor.dev, priceSource: PriceSourceType.siteCollection),
      ),
      todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
    ],
    child: const OrarioApp(),
  ));
  await _settle(tester);
  await tester.tap(find.text(S.shopping).last);
  await _settle(tester);
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('empty state, quick add, restore, narrow screen with large text', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(420, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _open(tester);
    expect(find.text(SS6.planEmptyTitle), findsOneWidget);
    expect(find.text(S.goToPlan), findsOneWidget);
    // One "+" only, inside the field; with nothing typed it just focuses it.
    expect(find.byKey(const ValueKey('extra_add_top')), findsOneWidget);
    expect(find.byIcon(Icons.add_rounded), findsOneWidget);
    await _tap(tester, find.byKey(const ValueKey('extra_add_top')));
    expect(tester.widget<TextField>(find.byKey(const ValueKey('quick_add'))).focusNode!.hasFocus, isTrue);
    expect(find.byType(CheckboxListTile), findsNothing);

    await tester.enterText(find.byKey(const ValueKey('quick_add')), 'молоко, хліб, 10 яєць');
    await _tap(tester, find.byKey(const ValueKey('extra_add_top')));
    expect(find.text('молоко'), findsOneWidget);
    expect(find.text('хліб'), findsOneWidget);
    expect(find.text('Яйця — 10 шт'), findsOneWidget);
    expect(find.text(SS6.added(3)), findsOneWidget);
    expect(find.textContaining(S.boughtOf(0, 3)), findsOneWidget);

    // Too long a name stays in the field, the rest is added.
    final long = 'а' * 61;
    await tester.enterText(find.byKey(const ValueKey('quick_add')), 'сіль, $long');
    await _tap(tester, find.byKey(const ValueKey('extra_add_top')));
    expect(find.text('сіль'), findsOneWidget);
    final field = tester.widget<TextField>(find.byKey(const ValueKey('quick_add')));
    expect(field.controller!.text, long);

    await _tap(tester, find.text('молоко'));
    expect(find.text('молоко'), findsNothing);
    await _tap(tester, find.byKey(const ValueKey('bought_block')));
    expect(find.text('молоко'), findsOneWidget);
    await _tap(tester, find.text(SS6.restore));
    expect(find.byKey(const ValueKey('bought_block')), findsNothing);
    expect(find.textContaining(S.boughtOf(0, 4)), findsOneWidget);

    // A full list on the narrowest phone with the largest text.
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([
        PlanEntry(date: DateTime.utc(2026, 10, 14), meal: MealType.dinner, recipeId: 'borscht', portions: 2),
      ]),
      'pantry_v1': '[]',
      'shopping_extras_v1': '[{"id":"1","title":"Зубна паста для всієї родини","checked":true},'
          '{"id":"2","title":"Серветки паперові великі","checked":false}]',
      'budget_base_period': 'week',
      'budget_base_kopecks': 10000,
      'user_location_v1':
          '{"lat":50.45,"lon":30.52,"label":"Київ, вул. Хрещатик, 1","source":"address"}',
    });
    tester.view.physicalSize = const Size(320, 640);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    await _open(tester);
    expect(tester.takeException(), isNull);
    await _tap(tester, find.byKey(const ValueKey('bought_block')));
    await _tap(tester, find.byKey(const ValueKey('store_row')));
    expect(tester.takeException(), isNull);
    await _tap(tester, find.byKey(const ValueKey('leftovers_toggle')));
    expect(tester.takeException(), isNull);
    expect(find.byType(ReceiptCard), findsOneWidget);
    expect(find.text(SS6.budgetOver), findsOneWidget);
    await _tap(tester, find.text(SS6.budgetOver));
    expect(find.text(SS6.purchase), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
