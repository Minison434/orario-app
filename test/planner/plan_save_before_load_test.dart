import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('adding a dish before the plan is loaded does not erase the stored plan', () async {
    final day = DateTime.utc(2026, 12, 22);
    final stored = PlanEntry(date: day, meal: MealType.lunch, recipeId: 'borshch', portions: 2);
    SharedPreferences.setMockInitialValues({'meal_plan_v1': encodePlan([stored])});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final notifier = c.read(mealPlanProvider.notifier);
    await expectLater(
      () async => notifier.add(date: day, meal: MealType.dinner, recipeId: 'syrnyky'),
      throwsStateError,
    );
    final plan = await c.read(mealPlanProvider.future);
    expect(plan.entries.map((e) => e.recipeId), ['borshch']);
    await notifier.add(date: day, meal: MealType.dinner, recipeId: 'syrnyky');
    final prefs = await SharedPreferences.getInstance();
    expect(decodePlan(prefs.getString('meal_plan_v1')).length, 2);
  });
}
