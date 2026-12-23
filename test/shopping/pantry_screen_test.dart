import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s6.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/router/app_router.dart';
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

Future<void> _open(WidgetTester tester, Map<String, Object> prefs) async {
  SharedPreferences.setMockInitialValues({
    'meal_plan_v1': encodePlan([
      PlanEntry(date: DateTime.utc(2026, 10, 14), meal: MealType.dinner, recipeId: 'borscht', portions: 2),
    ]),
    ...prefs,
  });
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

Finder _key(String key) => find.byKey(ValueKey(key));

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('pantry section, move and undo, sheet, narrow screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await _open(tester, const {});
    // Folded at first: only the header with the count.
    await tester.scrollUntilVisible(_key('pantry_block'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text(SS6.pantryBlock(3)), findsOneWidget);
    expect(find.text('Сіль'), findsNothing);

    await _tap(tester, _key('pantry_block'));
    expect(find.text('Сіль'), findsOneWidget);
    expect(tester.takeException(), isNull);
    final row = _key('pantry_item_salt_mass');
    expect(tester.getSize(row).height, greaterThanOrEqualTo(Gap.minTouch));

    await _tap(tester, row);
    expect(find.text(SS6.pantryMoved('Сіль')), findsOneWidget);
    expect(find.text(SS6.pantryBlock(2)), findsOneWidget);
    expect(row, findsNothing);
    await tester.tap(find.text(SS6.restore));
    await _settle(tester);
    expect(find.text(SS6.pantryBlock(3)), findsOneWidget);

    // The sheet saves each tap at once.
    await _tap(tester, _key('pantry_edit'));
    expect(find.byType(OSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
    final chip = _key('pantry_chip_salt');
    expect(tester.widget<FilterChip>(chip).selected, isTrue);
    await _tap(tester, chip);
    expect(tester.widget<FilterChip>(chip).selected, isFalse);
    expect((await SharedPreferences.getInstance()).getString('pantry_v1'), isNot(contains('"salt"')));
    expect(tester.takeException(), isNull);

    // A plan that is all at home is still a plan; old "bought" marks do not count.
    await _open(tester, const {
      'pantry_v1': '["beet","cabbage","potato","carrot","onion","tomato_paste","pork",'
          '"sunflower_oil","salt","bay_leaf"]',
      'shopping_checked_v1': <String>['20261012-20261018|salt|mass'],
    });
    expect(find.text(SS6.planEmptyTitle), findsNothing);
    expect(find.textContaining(S.boughtOf(0, 0)), findsNothing);
    expect(_key('bought_block'), findsNothing);
    await tester.scrollUntilVisible(_key('pantry_block'), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text(SS6.pantryBlock(10)), findsOneWidget);
    expect(tester.takeException(), isNull);

    // With nothing at home the section is gone; the food screen still opens the sheet.
    await _open(tester, const {'pantry_v1': '[]'});
    expect(_key('pantry_block'), findsNothing);
    final container = ProviderScope.containerOf(tester.element(find.byType(OrarioApp)));
    container.read(routerProvider).go('/food');
    await _settle(tester);
    await tester.scrollUntilVisible(_key('pantry_row'), 200, scrollable: find.byType(Scrollable).last);
    expect(find.text(SS6.pantryBlock(0)), findsOneWidget);
    await _tap(tester, _key('pantry_row'));
    expect(find.byType(OSheet), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
