import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('the plan screen fits 320 wide with text twice as large', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': '[{"date":"2026-10-14","meal":"breakfast","recipe":"oatmeal_apple","portions":99},'
          '{"date":"2026-10-14","meal":"lunch","recipe":"borscht","portions":2}]',
    });
    // The view, not only the surface: MediaQuery has to report the width too.
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(420, 1000);
    addTearDown(tester.view.reset);

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);
    await tester.tap(find.text(S.planner).last);
    await _settle(tester);

    // Only the plan tab is what is checked: the other tabs are not on screen.
    final errors = <String>[];
    final old = FlutterError.onError!;
    FlutterError.onError = (details) => errors.add(details.toString());
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    tester.view.physicalSize = const Size(320, 640);
    await _settle(tester);
    final button = tester.getSize(find.byKey(const ValueKey('auto_plan_button')));
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -400));
      await _settle(tester);
    }
    // The dish picker with its filters open fits as well.
    final invite = find.text(SS2.invite(S.dinner)).first;
    await tester.ensureVisible(invite);
    await _settle(tester);
    await tester.tap(invite);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('picker_filters')));
    await _settle(tester);
    await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -500));
    await _settle(tester);
    expect(find.text(S.chooseDish), findsOneWidget);
    Navigator.of(tester.element(find.text(S.chooseDish))).pop();
    await _settle(tester);

    // The day view with the headers of the meals.
    final container = ProviderScope.containerOf(tester.element(find.byType(OrarioApp)));
    container.read(plannerViewProvider.notifier).setPeriod(PlanPeriod.day);
    await _settle(tester);
    for (var i = 0; i < 6; i++) {
      await tester.drag(find.byType(CustomScrollView).last, const Offset(0, -400));
      await _settle(tester);
    }
    expect(find.text(SS2.addDinner), findsOneWidget);
    expect(find.byTooltip(SS2.addLunch), findsOneWidget);
    FlutterError.onError = old;

    expect(button.height, greaterThanOrEqualTo(48));
    expect(errors, isEmpty);
  });
}
