import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('adjustDayPortions gives every dish of the day its own number, batches and other days stay', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(mealPlanProvider.future);
    final plan = container.read(mealPlanProvider.notifier);

    final day = DateTime.utc(2026, 10, 14);
    final other = DateTime.utc(2026, 10, 15);
    await plan.add(date: day, meal: MealType.lunch, recipeId: 'soup', portions: 2);
    await plan.add(date: day, meal: MealType.dinner, recipeId: 'pasta', portions: 2);
    await plan.add(date: other, meal: MealType.lunch, recipeId: 'soup', portions: 2);
    await plan.addAll([
      PlanEntry(date: day, meal: MealType.dinner, recipeId: 'batch', portions: 2, batchId: 'b1'),
    ]);

    await plan.adjustDayPortions(day, (e) => e.recipeId == 'soup' ? 1 : 3);

    int portionsOf(DateTime d, String recipeId) => container
        .read(mealPlanProvider)
        .value!
        .entriesOn(d)
        .firstWhere((e) => e.recipeId == recipeId)
        .portions;
    expect(portionsOf(day, 'soup'), 1);
    expect(portionsOf(day, 'pasta'), 3);
    expect(portionsOf(day, 'batch'), 2); // batch is not touched
    expect(portionsOf(other, 'soup'), 2); // other day is not touched
  });

  test('adjustDayPortions keeps the number inside 1..99', () async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(mealPlanProvider.future);
    final plan = container.read(mealPlanProvider.notifier);
    final day = DateTime.utc(2026, 10, 14);
    await plan.add(date: day, meal: MealType.lunch, recipeId: 'a');
    await plan.add(date: day, meal: MealType.dinner, recipeId: 'b');

    await plan.adjustDayPortions(day, (e) => e.recipeId == 'a' ? 0 : 500);

    final entries = container.read(mealPlanProvider).value!.entriesOn(day);
    expect(entries.firstWhere((e) => e.recipeId == 'a').portions, 1);
    expect(entries.firstWhere((e) => e.recipeId == 'b').portions, 99);
  });
}
