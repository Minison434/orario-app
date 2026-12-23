import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../nutrition/data/nutrition_providers.dart';
import '../../recipes/data/seed_repository.dart';
import '../domain/batch_plan.dart';
import '../domain/day_stats.dart';
import 'planner_providers.dart';

/// What one day of the plan adds up to (dishes, cooking time, calories); null until data is loaded.
final dayStatsProvider = Provider.family<DayStats?, DateTime>((ref, day) {
  final data = ref.watch(seedDataProvider).value;
  final plan = ref.watch(mealPlanProvider).value;
  final nutrition = ref.watch(nutritionCalculatorProvider);
  if (data == null || plan == null || nutrition == null) return null;

  final entries = plan.entriesOn(day);
  final recipes = data.recipesById;
  return dayStats(
    [for (final e in entries) DayDish(recipeId: e.recipeId, portions: e.portions)],
    // A dish from an earlier batch is only warmed up: it adds no cooking time.
    minutes: {
      for (final e in entries)
        if (cookingOf(plan, e)?.isCookDay ?? true) e.recipeId: recipes[e.recipeId]?.minutes ?? 0,
    },
    kcalPerServing: {
      for (final e in entries)
        if (recipes[e.recipeId] != null)
          e.recipeId: nutrition.recipe(recipes[e.recipeId]!, portions: recipes[e.recipeId]!.servings).perServingKcal,
    },
  );
});
