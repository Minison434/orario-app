import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_common.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/widgets/qty_stepper.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/today/presentation/today_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  // Two adults and a child: 1 + 1 + 0.6 = 2.6 portions, rounded up to 3.
  setUp(() => SharedPreferences.setMockInitialValues({
        'family_v1': '[{"id":"1","type":"adult","percent":100,"kcal":2000},'
            '{"id":"2","type":"adult","percent":100,"kcal":2000},'
            '{"id":"3","type":"child","percent":60,"kcal":1500}]',
      }));

  testWidgets('a new dish is planned for the whole family, the day can be adjusted', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    // "Today" counts nothing for an empty day, so it has no calories row yet.
    final container = ProviderScope.containerOf(tester.element(find.byType(TodayScreen)));
    expect(find.textContaining('ккал'), findsNothing);

    await tester.tap(find.text(S.planner).last);
    await _settle(tester);
    await tester.tap(find.text(S.periodDay));
    await _settle(tester);

    // Add borscht for breakfast: 3 portions, not the old 2.
    await tester.tap(find.text(SS2.addBreakfast));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('picker_filters')));
    await _settle(tester);
    await tester.tap(find.text(S.pickerAll));
    await _settle(tester);
    await tester.tap(find.text('Борщ').last);
    await _settle(tester);
    expect(find.textContaining(servingsText(3)), findsWidgets);
    // Already right for the family: no "adjust" button.
    expect(find.text(S.adjustPortions), findsNothing);

    // Change the dish to 1 portion: the button to adjust the day appears and fixes it.
    await tester.ensureVisible(find.text(servingsText(3)));
    await tester.pump();
    await tester.tap(find.text(servingsText(3)));
    await _settle(tester);
    for (var i = 0; i < 2; i++) {
      await tester.tap(find.byTooltip(SCommon.decrease));
      await _settle(tester);
    }
    Navigator.of(tester.element(find.byType(QtyStepper))).pop();
    await _settle(tester);
    expect(find.textContaining(servingsText(1)), findsWidgets);
    expect(find.text(S.adjustPortions), findsOneWidget);
    await tester.tap(find.text(S.adjustPortions));
    await _settle(tester);
    expect(find.textContaining(servingsText(3)), findsWidgets);
    expect(find.text(S.adjustPortions), findsNothing);

    // Undo brings back the portions of the very same entry.
    List<(String, int)> saved() =>
        [for (final e in container.read(mealPlanProvider).value!.entries) (e.id, e.portions)];
    final id = saved().single.$1;
    // The message of the added dish leaves first, then this one slides in.
    await _settle(tester);
    await tester.tap(find.text(SS2.undo));
    await _settle(tester);
    expect(saved(), [(id, 1)]);

    // With a dish on the day "Today" shows the calories against the goal of all
    // three: 2000 + 2000 + 1500.
    await tester.tap(find.text(S.navToday).last);
    await _settle(tester);
    final row = find.textContaining(RegExp('^Калорії: ≈ .* з 5\u00A0500\$'), skipOffstage: false);
    expect(row, findsOneWidget);
    expect(container.read(effectiveCalorieGoalProvider), 5500);
  });
}
