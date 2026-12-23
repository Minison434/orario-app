import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/qty_stepper.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/presentation/day_view.dart';
import 'package:my_app/features/planner/presentation/month_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  testWidgets('day, month and both sheets fit 320 wide at text scale 2', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': '[{"date":"2026-10-14","meal":"breakfast","recipe":"oatmeal_apple","portions":2},'
          '{"date":"2026-10-14","meal":"lunch","recipe":"borscht","portions":99}]',
    });
    await tester.binding.setSurfaceSize(const Size(320, 700));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final day = DateTime.utc(2026, 10, 14);
    final page = ValueNotifier<Widget>(DayView(day: day));
    addTearDown(page.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(day),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: ValueListenableBuilder<Widget>(
              valueListenable: page,
              builder: (_, child, _) => child,
            ),
          ),
        ),
      ),
    ));
    await _settle(tester);
    expect(find.text('Борщ'), findsOneWidget);
    expect(tester.takeException(), isNull);

    Future<void> tap(Finder finder) async {
      await tester.ensureVisible(finder);
      await tester.pump();
      await tester.tap(finder);
      await _settle(tester);
    }

    // The batch sheet.
    await tap(find.byTooltip(SS2.dishActions).last);
    await tap(find.text(S.batchMake));
    expect(find.text(S.batchTitle), findsOneWidget);
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text(S.batchTitle))).pop();
    await _settle(tester);

    // The copy sheet with its calendar.
    await tap(find.text(S.copyDay));
    await tap(find.text(S.copyPickDates));
    expect(find.text(S.selectedDays(0)), findsOneWidget);
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text(S.copyDayTitle))).pop();
    await _settle(tester);

    // Each meal with a dish has its header and "+"; the others only the button.
    for (final add in [SS2.addBreakfast, SS2.addLunch]) {
      expect(tester.getSize(find.byTooltip(add)).height, greaterThanOrEqualTo(48));
    }
    expect(find.text(SS2.addDinner), findsOneWidget);

    // The portions sheet, with the largest number.
    await tap(find.text(servingsText(99)));
    expect(find.byType(QtyStepper), findsOneWidget);
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.byType(QtyStepper))).pop();
    await _settle(tester);

    // The menu of a dish.
    await tap(find.byTooltip(SS2.dishActions).first);
    expect(find.text(S.removeDish), findsOneWidget);
    expect(tester.takeException(), isNull);
    Navigator.of(tester.element(find.text(S.removeDish))).pop();
    await _settle(tester);

    page.value = MonthView(range: DateRange.month(day));
    await _settle(tester);
    expect(find.byKey(const ValueKey('month_dot')), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });
}
