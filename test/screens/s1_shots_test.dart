// Pictures of the "Today" screen.
import 'package:flutter/widgets.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/stores/data/location_providers.dart';

import 'shot_data.dart';
import 'shot_kit.dart';

/// A plan with three meals on the given October days, plus a week budget and a
/// small family, as in `shotPrefs`.
Map<String, Object> _prefs(List<int> days) => {
      'meal_plan_v1': encodePlan([
        for (final day in days)
          for (final (meal, recipe) in const [
            (MealType.breakfast, 'oatmeal_apple'),
            (MealType.lunch, 'borscht'),
          ])
            PlanEntry(
              date: DateTime.utc(2026, 10, day),
              meal: meal,
              recipeId: recipe,
              portions: 3,
            ),
      ]),
      'budget_base_period': 'week',
      'budget_base_kopecks': 100000,
    };

/// Today (14 October): a dish without a price next to a priced one, and only an
/// unpriced dish. Budget set, so the sums show their budget state.
final Map<String, Object> _unpricedMixedPrefs = {
  'meal_plan_v1': encodePlan([
    PlanEntry(date: DateTime.utc(2026, 10, 14), meal: MealType.lunch, recipeId: shotUnpricedRecipeId, portions: 2),
    PlanEntry(date: DateTime.utc(2026, 10, 14), meal: MealType.dinner, recipeId: 'borscht', portions: 2),
  ]),
  'budget_base_period': 'week',
  'budget_base_kopecks': 100000,
};

final Map<String, Object> _unpricedOnlyPrefs = {
  'meal_plan_v1': encodePlan([
    PlanEntry(date: DateTime.utc(2026, 10, 14), meal: MealType.lunch, recipeId: shotUnpricedRecipeId, portions: 2),
  ]),
  'budget_base_period': 'week',
  'budget_base_kopecks': 100000,
};

void main() {
  // No debug banner on the pictures.
  WidgetsApp.debugAllowBannerOverride = false;

  screenShot('s1_unpriced_mixed', route: '/today', prefs: _unpricedMixedPrefs,
      seedChange: shotWithUnpriced);
  screenShot('s1_unpriced_only', route: '/today', prefs: _unpricedOnlyPrefs,
      seedChange: shotWithUnpriced);

  screenShot('s1_day', route: '/today', size: const Size(412, 1500));
  screenShot('s1_day_large', route: '/today', textScale: 1.3, size: const Size(412, 2000));
  screenShot('s1_empty_day', route: '/today', prefs: _prefs([13, 16]));
  screenShot('s1_empty_week', route: '/today', empty: true);
  screenShot('s1_address', route: '/today', prefs: _prefs([14]), size: const Size(412, 1400),
      overrides: [locationPromptEnabledProvider.overrideWithValue(true)]);
  screenShot('s1_error', route: '/today', overrides: [
    // An Error is not retried by Riverpod, so no timer is left behind.
    seedDataProvider.overrideWith((ref) => throw StateError('catalog')),
  ]);
}
