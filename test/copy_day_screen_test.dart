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

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('copy a planned day to other days of the week and undo it', (tester) async {
    // Wednesday 14 October 2026 has breakfast and lunch planned.
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1':
          '[{"date":"2026-10-14","meal":"breakfast","recipe":"oatmeal_apple","portions":2},'
              '{"date":"2026-10-14","meal":"lunch","recipe":"borscht","portions":4}]',
    });
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const OrarioApp()));
    await settle(tester);

    await tester.tap(find.text(S.planner).last);
    await settle(tester);
    await tester.tap(find.text(S.periodDay));
    await settle(tester);

    // The copy button shows because the day has dishes.
    expect(find.text(S.copyDay), findsOneWidget);
    await tester.tap(find.text(S.copyDay));
    await settle(tester);
    expect(find.text(S.copyDayTitle), findsOneWidget);
    expect(find.text(S.copyOtherDaysOfWeek), findsOneWidget);
    // Monday and Tuesday have passed: the other days of the week are 15-18.
    expect(find.text(S.copyDaysCount(4)), findsWidgets);
    expect(find.text(S.copyDaysCount(6)), findsNothing);

    // Copy to the other days of the week: 2 dishes on 4 days.
    await tester.tap(find.text(S.copyOtherDaysOfWeek));
    await settle(tester);
    var plan = container.read(mealPlanProvider).value!;
    expect(plan.entries.length, 2 + 8);
    expect(plan.entriesOn(DateTime.utc(2026, 10, 18)).length, 2);
    expect(plan.entriesOn(DateTime.utc(2026, 10, 12)).length, 0);
    expect(find.text(S.copiedTo(2, 4)), findsOneWidget);
    expect(S.copiedTo(2, 4), 'Скопійовано: 2 страви на 4 дні');

    // Undo removes exactly the copies.
    await tester.tap(find.text(SS2.undo));
    await settle(tester);
    plan = container.read(mealPlanProvider).value!;
    expect(plan.entries.length, 2);

    // Copy again, then pick dates by hand: the 20th and the 21st.
    await tester.tap(find.text(S.copyDay));
    await settle(tester);
    await tester.tap(find.text(S.copyPickDates));
    await settle(tester);
    await tester.tap(find.text('20'));
    await tester.tap(find.text('21'));
    await tester.pump();
    expect(find.text(S.selectedDays(2)), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, S.copyButton));
    await settle(tester);
    plan = container.read(mealPlanProvider).value!;
    expect(plan.entriesOn(DateTime.utc(2026, 10, 20)).length, 2);
    expect(plan.entriesOn(DateTime.utc(2026, 10, 21)).length, 2);
    expect(plan.entries.length, 2 + 4);
  });
}
