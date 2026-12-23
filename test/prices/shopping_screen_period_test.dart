import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';

import 'shopping_screen_helpers.dart';

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  testWidgets('next week tab shows the next week items', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([
        PlanEntry(date: DateTime.utc(2026, 10, 20), meal: MealType.dinner, recipeId: 'borscht', portions: 2),
        PlanEntry(date: DateTime.utc(2026, 10, 27), meal: MealType.dinner, recipeId: 'borscht', portions: 4),
      ]),
    });

    // Tall view: the list is lazy and the store card sits above the items.
    await pumpApp(tester, DateTime.utc(2026, 10, 19), size: const Size(420, 2400));
    await openDetails(tester, 'beet');
    expect(find.textContaining('Потрібно 150 г'), findsOneWidget);
    expect(find.textContaining('Потрібно 300 г'), findsNothing);
    await tester.tapAt(const Offset(10, 10));
    await settle(tester);

    await tester.ensureVisible(find.byKey(const ValueKey('shop_period_nextWeek')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('shop_period_nextWeek')));
    await settle(tester);
    await openDetails(tester, 'beet');
    expect(find.textContaining('Потрібно 300 г'), findsOneWidget);
    expect(find.textContaining('Потрібно 150 г'), findsNothing);
  });
}
