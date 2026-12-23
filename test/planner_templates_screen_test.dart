import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  setUp(() => SharedPreferences.setMockInitialValues({
        'meal_plan_v1': encodePlan([
          PlanEntry(
              date: DateTime.utc(2026, 10, 14),
              meal: MealType.breakfast,
              recipeId: 'borscht',
              portions: 2),
          PlanEntry(
              date: DateTime.utc(2026, 10, 15),
              meal: MealType.lunch,
              recipeId: 'borscht',
              portions: 3),
          PlanEntry(
              date: DateTime.utc(2026, 10, 19),
              meal: MealType.dinner,
              recipeId: 'borscht',
              portions: 4),
        ]),
      }));

  testWidgets('copy a week, save a template, apply it, rename and delete it', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const OrarioApp()));
    await _settle(tester);
    await tester.tap(find.text(S.planner).last);
    await _settle(tester);

    List<PlanEntry> entries() => container.read(mealPlanProvider).value!.entries;
    Set<String> ids() => {for (final e in entries()) e.id};
    Future<void> menu(String item) async {
      await _tap(tester, find.byTooltip(SS2.more));
      await tester.tap(find.text(item));
      await _settle(tester);
    }

    // Copy this week into the next one, then take it back.
    final initial = ids();
    expect(initial, hasLength(3));
    await menu(SS2.copyWeek);
    expect(find.text(SS2.copyFrom('12–18 жовтня 2026')), findsOneWidget);
    expect(find.text('19–25 жовтня 2026'), findsOneWidget);
    // The source week is skipped when stepping back.
    await _tap(tester, find.byTooltip(S.prevPeriod).last);
    expect(find.text('5–11 жовтня 2026'), findsOneWidget);
    await _tap(tester, find.byTooltip(S.nextPeriod).last);
    expect(find.text('19–25 жовтня 2026'), findsOneWidget);
    await _tap(tester, find.text(SS2.copy));
    expect(find.text(SS2.copiedDishes(2)), findsOneWidget);
    expect(ids(), hasLength(5));
    expect(ids(), containsAll(initial));
    await tester.tap(find.text(SS2.undo));
    await _settle(tester);
    expect(ids(), initial);

    // Save this week as a template; an empty name is refused.
    await menu(SS2.saveTemplate);
    await _tap(tester, find.text(S.save));
    expect(find.text(SS2.templateBadName), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Мій тиждень');
    await _tap(tester, find.text(S.save));
    expect(find.text(SS2.templateSaved), findsOneWidget);

    // Apply it to the next week, replacing what is there, then take it back.
    tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
    await tester.pump();
    await _tap(tester, find.byTooltip(S.nextPeriod));
    await menu(SS2.templates);
    expect(find.text(SS2.autoPlanDishCount(2)), findsOneWidget);
    await _tap(tester, find.text('Мій тиждень'));
    await _tap(tester, find.text(SS2.replaceAll));
    await _tap(tester, find.text(SS2.apply));
    expect(find.text(SS2.templateApplied), findsOneWidget);
    final nextWeek = entries().where((e) => !e.date.isBefore(DateTime.utc(2026, 10, 19)));
    expect([for (final e in nextWeek) e.portions]..sort(), [2, 3]);
    expect(ids(), isNot(equals(initial)));
    await tester.tap(find.text(SS2.undo));
    await _settle(tester);
    expect(ids(), initial);

    // Rename, then delete.
    await menu(SS2.templates);
    await _tap(tester, find.byTooltip(SS2.templateActions));
    await tester.tap(find.text(SS2.rename));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), 'Осінь');
    await _tap(tester, find.text(S.save));
    expect(find.text('Осінь'), findsOneWidget);
    expect(find.text('Мій тиждень'), findsNothing);

    await _tap(tester, find.byTooltip(SS2.templateActions));
    await tester.tap(find.text(SS2.delete));
    await _settle(tester);
    expect(find.text(SS2.deleteTemplateTitle), findsOneWidget);
    await tester.tap(find.text(SS2.delete));
    await _settle(tester);
    expect(find.text(SS2.noTemplates), findsOneWidget);
  });
}
