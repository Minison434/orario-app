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
  testWidgets('"Скласти тиждень": preview, another variant, add to the plan, undo', (tester) async {
    SharedPreferences.setMockInitialValues({
      // A weekly budget so the sheet reports against it; gluten avoided.
      'food_prefs_v1': '{"allergens":["gluten"]}',
    });
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    late ProviderContainer container;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        // Wednesday: the week has five days left (Wednesday to Sunday).
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: Builder(builder: (context) {
        container = ProviderScope.containerOf(context);
        return const OrarioApp();
      }),
    ));
    await _settle(tester);

    await tester.tap(find.text(S.planner).last);
    await _settle(tester);
    await tester.tap(find.text(S.autoPlanTitle));
    await _settle(tester);

    // The sheet: 5 days x 3 meals (a main dish can bring a side dish along), totals, no budget hint yet.
    expect(find.text(S.autoPlanTitle), findsWidgets);
    // Dishes (as many as rows) and what to buy; calories on a line of their own.
    final summary = find.textContaining('ккал на день з ');
    expect(summary, findsOneWidget);
    final rows = find.byKey(const ValueKey('auto_plan_dish_title')).evaluate().length;
    expect(find.textContaining('${SS2.autoPlanDishCount(rows)} · купити\u00a0'), findsOneWidget);
    expect(tester.widget<Text>(summary).data, contains('ккал на день з '));
    expect(find.text(S.autoPlanNoBudget), findsOneWidget);

    // Another variant is a different plan (the dish list text changes).
    String dishes() => tester
        .widgetList<Text>(find.byKey(const ValueKey('auto_plan_dish_title')))
        .map((t) => t.data)
        .join('|');
    final first = dishes();
    await tester.tap(find.byKey(const ValueKey('auto_plan_another')));
    await _settle(tester);
    expect(summary, findsOneWidget);
    expect(dishes(), isNot(first));

    // Accept: the dishes are in the plan, the sheet is closed, undo is offered.
    expect(container.read(mealPlanProvider).value!.entries, isEmpty);
    await tester.tap(find.byKey(const ValueKey('auto_plan_accept')));
    await _settle(tester);
    expect(find.text(S.autoPlanDone), findsOneWidget);
    final plan = container.read(mealPlanProvider).value!;
    // Fifteen meals, each with a main dish and sometimes a side dish.
    expect(plan.entries.length, greaterThanOrEqualTo(15));
    expect({for (final e in plan.entries) (e.date, e.meal)}.length, 15);
    expect(plan.entries.every((e) => !e.date.isBefore(DateTime.utc(2026, 10, 14))), isTrue);
    expect(plan.entries.map((e) => e.meal).toSet(),
        {MealType.breakfast, MealType.lunch, MealType.dinner});

    // Undo removes exactly what was added.
    await tester.tap(find.text(SS2.undo));
    await _settle(tester);
    expect(container.read(mealPlanProvider).value!.entries, isEmpty);
  });
}
