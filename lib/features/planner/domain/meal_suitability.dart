import '../../recipes/domain/recipe.dart';
import 'meal_plan.dart';

/// Categories of dishes that usually suit each meal. Used to show the
/// fitting dishes first when picking a dish for, say, breakfast. A person can
/// always switch to "all dishes".
const _suitable = <MealType, Set<RecipeCategory>>{
  MealType.breakfast: {
    RecipeCategory.breakfast,
    RecipeCategory.sandwiches,
    RecipeCategory.desserts,
  },
  MealType.lunch: {
    RecipeCategory.soups,
    RecipeCategory.home,
    RecipeCategory.ukrainian,
    RecipeCategory.italian,
    RecipeCategory.japanese,
    RecipeCategory.chinese,
    RecipeCategory.burgers,
    RecipeCategory.salads,
    RecipeCategory.sides,
    RecipeCategory.sandwiches,
  },
  MealType.dinner: {
    RecipeCategory.home,
    RecipeCategory.ukrainian,
    RecipeCategory.italian,
    RecipeCategory.japanese,
    RecipeCategory.chinese,
    RecipeCategory.burgers,
    RecipeCategory.salads,
    RecipeCategory.sides,
    RecipeCategory.soups,
  },
  MealType.snack: {
    RecipeCategory.snacks,
    RecipeCategory.desserts,
    RecipeCategory.sandwiches,
    RecipeCategory.salads,
  },
};

/// Whether [recipe] fits [meal]. A meal said by the person wins; otherwise
/// at least one of the categories of the dish must fit.
bool suitsMeal(MealType meal, Recipe recipe) {
  if (recipe.meals.isNotEmpty) return recipe.meals.contains(meal);
  return recipe.categories.any((c) => _suitable[meal]!.contains(c));
}
