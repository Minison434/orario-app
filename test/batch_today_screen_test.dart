import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s1.dart';
import 'package:my_app/core/l10n/s_s6.dart';
import 'package:my_app/core/router/app_router.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/batch_plan.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/presentation/cooking_mode_screen.dart';
import 'package:my_app/features/recipes/domain/storage.dart';
import 'package:my_app/features/shopping/data/shopping_period.dart';
import 'package:my_app/features/today/presentation/today_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/shot_data.dart';

/// Borscht keeps 3 days: one batch of 6 portions on Oct 14, 15 and 16.
final _batchId = newBatchId('borscht', DateTime.utc(2026, 10, 14), MealType.lunch);

List<PlanEntry> _batch() => [
      for (final day in [14, 15, 16])
        PlanEntry(
          date: DateTime.utc(2026, 10, day),
          meal: MealType.lunch,
          recipeId: 'borscht',
          portions: 2,
          batchId: _batchId,
        ),
    ];

SeedData? _seed;

Future<SeedData> _seedOf(WidgetTester tester) async {
  _seed ??= (await tester.runAsync(loadShotSeed))!;
  return _seed!;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _launch(WidgetTester tester, SeedData seed, DateTime today) async {
  await tester.binding.setSurfaceSize(const Size(420, 1600));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(today),
      baseSeedProvider.overrideWith((ref) => seed),
    ],
    child: const OrarioApp(),
  ));
  await _settle(tester);
}

void main() {
  testWidgets('cook day: "Готувати" and "на 3 дні", the cook screen gets all 6 portions', (tester) async {
    SharedPreferences.setMockInitialValues({'meal_plan_v1': encodePlan(_batch())});
    await _launch(tester, await _seedOf(tester), DateTime.utc(2026, 10, 14));

    expect(find.text(SS1.forDays(daysText(3))), findsOneWidget);
    expect(find.textContaining('готувати ≈'), findsOneWidget);
    await tester.tap(find.text(SS1.cook));
    await _settle(tester);

    // The cook screen opens with all 6 portions of the batch.
    final cook = find.byType(CookingModeScreen);
    expect(cook, findsOneWidget);
    expect(tester.widget<CookingModeScreen>(cook).portions, 6);
  });

  testWidgets('second day: no cook button, the line "Із заготовки від 14 жовтня"', (tester) async {
    SharedPreferences.setMockInitialValues({'meal_plan_v1': encodePlan(_batch())});
    await _launch(tester, await _seedOf(tester), DateTime.utc(2026, 10, 15));

    expect(find.text(SS1.cook), findsNothing);
    // Nothing is cooked today, so the header names no cooking time.
    expect(find.textContaining('готувати ≈'), findsNothing);
    expect(find.textContaining('Із заготовки від 14 жовтня'), findsOneWidget);
  });

  testWidgets('second day: "Покупки" on today show that the batch covers the list', (tester) async {
    SharedPreferences.setMockInitialValues({'meal_plan_v1': encodePlan(_batch())});
    await _launch(tester, await _seedOf(tester), DateTime.utc(2026, 10, 15));
    final container = ProviderScope.containerOf(tester.element(find.byType(TodayScreen)));

    container.read(routerProvider).go('/shopping');
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('shop_period_today')));
    await _settle(tester);

    expect(container.read(shoppingPeriodProvider), ShoppingPeriod.today);
    expect(find.byKey(const ValueKey('batch_covered')), findsWidgets);
    expect(find.text(SS6.batchCovered), findsOneWidget);
  });
}
