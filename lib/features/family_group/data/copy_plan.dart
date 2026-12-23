import '../../planner/data/local_plan_store.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/domain/shareable_recipe.dart';

/// The dishes of the personal plan that can be shared (own recipes cannot).
Future<List<PlanEntry>> shareableLocalPlan() async {
  final entries = await const LocalPlanStore().watch().first;
  return [
    for (final e in entries)
      if (isShareableRecipeId(e.recipeId)) e,
  ];
}
