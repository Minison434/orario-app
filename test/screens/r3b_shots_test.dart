// Pictures of a batch (borscht cooked for 3 days) on Today and in Shopping.
import 'package:flutter/widgets.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/batch_plan.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';

import 'shot_kit.dart';

/// Borscht cooked once for [days] (lunch, 2 portions each day).
Map<String, Object> _batchPrefs(List<int> days) {
  final id = newBatchId('borscht', DateTime.utc(2026, 10, days.first), MealType.lunch);
  return {
    'meal_plan_v1': encodePlan([
      for (final day in days)
        PlanEntry(
          date: DateTime.utc(2026, 10, day),
          meal: MealType.lunch,
          recipeId: 'borscht',
          portions: 2,
          batchId: id,
        ),
    ]),
  };
}

/// Cooking day is today (14 October).
final _cookPrefs = _batchPrefs([14, 15, 16]);

/// Today (14 October) is the second day of the batch.
final _eatPrefs = _batchPrefs([13, 14, 15]);

void main() {
  // No debug banner on the pictures.
  WidgetsApp.debugAllowBannerOverride = false;

  screenShot('r3b_today_cook', route: '/today', prefs: _cookPrefs);
  screenShot('r3b_today_eat', route: '/today', prefs: _eatPrefs);

  screenShot('r3b_shop_cook', route: '/shopping', prefs: _cookPrefs,
      prepare: (tester, _) async => tapShotKey(tester, 'shop_period_today'));
  screenShot('r3b_shop_eat', route: '/shopping', prefs: _eatPrefs,
      prepare: (tester, _) async => tapShotKey(tester, 'shop_period_today'));
}
