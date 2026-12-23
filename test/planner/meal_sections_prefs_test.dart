import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/presentation/date_labels.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('the day shows only the meals the person chose (plus meals that already have a dish)',
      (tester) async {
    SharedPreferences.setMockInitialValues({
      // Two meals a day, no snack; a dish is already planned for the snack.
      'food_prefs_v1': '{"mainMeals":2,"snacks":false}',
      'meal_plan_v1': '[{"date":"2026-10-14","meal":"snack","recipe":"oatmeal_apple","portions":2}]',
    });
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    expect(find.text(mealLabel(MealType.breakfast)), findsNothing);
    expect(find.text(SS2.addBreakfast), findsNothing);
    // Empty meals are shown by their "add" button.
    expect(find.text(SS2.addLunch), findsOneWidget);
    expect(find.text(SS2.addDinner), findsOneWidget);
    // The snack has a dish, so it stays visible although snacks are off.
    expect(find.text(mealLabel(MealType.snack)), findsOneWidget);
    expect(find.text(S.navToday), findsWidgets);
  });
}
