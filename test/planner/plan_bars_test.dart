import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/presentation/plan_bars.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/shot_data.dart';

void main() {
  SeedData? seed;

  // Monday 12 to Sunday 18 October 2026, today is Wednesday the 14th.
  final today = DateTime.utc(2026, 10, 14);

  Future<void> pump(WidgetTester tester, List<int> days,
      {PlanPeriod period = PlanPeriod.week}) async {
    seed ??= (await tester.runAsync(loadShotSeed))!;
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([
        for (final day in days)
          PlanEntry(
            date: DateTime.utc(2026, 10, day),
            meal: MealType.lunch,
            recipeId: seed!.recipes.first.id,
            portions: 2,
          ),
      ]),
    });
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      baseSeedProvider.overrideWith((ref) => seed!),
      todayProvider.overrideWithValue(today),
    ]);
    addTearDown(container.dispose);
    container.read(plannerViewProvider.notifier).setPeriod(period);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp(theme: AppTheme.light(), home: const Scaffold(body: PlanBars())),
    ));
    await tester.pumpAndSettle();
  }

  Finder says(String text) => find.textContaining(text);

  testWidgets('empty meals of past days are not counted', (tester) async {
    // Monday has nothing; from Wednesday: 5 days of 3 meals, one is planned.
    await pump(tester, [13, 14]);
    expect(says(SS2.emptyMeals(14)), findsOneWidget);
  });

  testWidgets('an empty day ahead is counted', (tester) async {
    await pump(tester, [14, 15, 16, 17]);
    // 15 meals from Wednesday, four planned: Sunday is among the empty ones.
    expect(says(SS2.emptyMeals(11)), findsOneWidget);
  });

  testWidgets('a month says nothing about empty meals', (tester) async {
    await pump(tester, [14], period: PlanPeriod.month);
    expect(says('порожн'), findsNothing);
  });
}
