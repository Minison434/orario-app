import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';

import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../recipes/data/seed_repository.dart';
import '../domain/nutrition_calculator.dart';

const defaultCalorieGoal = 2000;
const minCalorieGoal = 800;
const maxCalorieGoal = 6000;
const _goalKey = 'kcal_goal_v1';

/// Daily calorie goal, saved on the device. A general target, not medical
/// advice.
class CalorieGoalNotifier extends AsyncNotifier<int> {
  @override
  Future<int> build() async {
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getInt(_goalKey);
    return (saved != null && saved >= minCalorieGoal && saved <= maxCalorieGoal)
        ? saved
        : defaultCalorieGoal;
  }

  Future<void> set(int kcal) async {
    if (kcal < minCalorieGoal || kcal > maxCalorieGoal) {
      throw RangeError.range(kcal, minCalorieGoal, maxCalorieGoal, 'kcal');
    }
    final prefs = await SharedPreferences.getInstance();
    await checkWrite(_goalKey, prefs.setInt(_goalKey, kcal));
    state = AsyncData(kcal);
  }
}

final calorieGoalProvider =
    AsyncNotifierProvider<CalorieGoalNotifier, int>(CalorieGoalNotifier.new);

/// Null until the seed data is loaded.
final nutritionCalculatorProvider = Provider<NutritionCalculator?>((ref) {
  final data = ref.watch(seedDataProvider).value;
  return data == null ? null : NutritionCalculator(ingredients: data.ingredients);
});

/// Calories of any date range; null until data is loaded.
final periodNutritionForProvider =
    Provider.family<PeriodNutrition?, DateRange>((ref, range) {
  final data = ref.watch(seedDataProvider).value;
  final plan = ref.watch(mealPlanProvider).value;
  final calc = ref.watch(nutritionCalculatorProvider);
  if (data == null || plan == null || calc == null) return null;
  return calc.period(plan: plan, range: range, recipes: data.recipesById);
});

/// Calories of the period shown in the planner.
final periodNutritionProvider = Provider<PeriodNutrition?>(
  (ref) => ref.watch(periodNutritionForProvider(ref.watch(plannerViewProvider).range)),
);
