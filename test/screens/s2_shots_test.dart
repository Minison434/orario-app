// Pictures of the "Plan" screen (S2) and its sheets.
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/data/week_templates_provider.dart';
import 'package:my_app/features/planner/domain/copy_week.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/week_template.dart';

import 'shot_data.dart';
import 'shot_kit.dart';

/// Two saved weeks. The demo household is replaced, so only the templates and
/// no plan are stored: the templates sheet covers the screen anyway.
final Map<String, Object> _templatePrefs = {
  'week_templates_v1': encodeWeekTemplates(const [
    WeekTemplate(id: 't1', name: 'Звичайний тиждень', dishes: [
      WeekDish(weekday: 1, meal: MealType.breakfast, recipeId: 'borscht', portions: 3),
      WeekDish(weekday: 2, meal: MealType.lunch, recipeId: 'borscht', portions: 3),
      WeekDish(weekday: 3, meal: MealType.dinner, recipeId: 'borscht', portions: 3),
    ]),
    WeekTemplate(id: 't2', name: 'Мало часу на кухню, гості у вихідні', dishes: [
      WeekDish(weekday: 6, meal: MealType.lunch, recipeId: 'borscht', portions: 6),
      WeekDish(weekday: 7, meal: MealType.lunch, recipeId: 'borscht', portions: 6),
    ]),
  ]),
};

/// Week 12-18 October: a dish without a price next to a priced one.
final Map<String, Object> _unpricedWeekPrefs = {
  'meal_plan_v1': encodePlan([
    PlanEntry(date: DateTime.utc(2026, 10, 14), meal: MealType.lunch, recipeId: shotUnpricedRecipeId, portions: 2),
    PlanEntry(date: DateTime.utc(2026, 10, 14), meal: MealType.dinner, recipeId: 'borscht', portions: 2),
    PlanEntry(date: DateTime.utc(2026, 10, 15), meal: MealType.breakfast, recipeId: 'oatmeal_apple', portions: 2),
  ]),
  'budget_base_period': 'week',
  'budget_base_kopecks': 100000,
};

final Map<String, Object> _clearWeekPrefs = {
  'meal_plan_v1': encodePlan([
    PlanEntry(date: DateTime.utc(2026, 10, 14), meal: MealType.breakfast, recipeId: 'oatmeal_apple', portions: 2),
  ]),
};

void main() {
  screenShot('s2_unpriced_week', route: '/planner', prefs: _unpricedWeekPrefs,
      seedChange: shotWithUnpriced);

  screenShot('s2_clear_week_dialog', route: '/planner', prefs: _clearWeekPrefs,
      prepare: (tester, _) async {
    await tester.tap(find.byTooltip(SS2.more));
    await settleShot(tester);
    await tester.tap(find.text(SS2.clearWeek));
    await settleShot(tester);
  });

  screenShot('s2_week', route: '/planner');

  screenShot('s2_week_empty', route: '/planner', empty: true);

  screenShot('s2_day', route: '/planner', prepare: (tester, container) async {
    container.read(plannerViewProvider.notifier).setPeriod(PlanPeriod.day);
  });

  screenShot('s2_portions', route: '/planner', prepare: (tester, container) async {
    container.read(plannerViewProvider.notifier).setPeriod(PlanPeriod.day);
    await settleShot(tester);
    await tester.tap(find.byTooltip(SS2.dishActions).first);
    await settleShot(tester);
    await tester.tap(find.text(SS2.portions));
    await settleShot(tester);
  });

  screenShot('s2_month', route: '/planner', prepare: (tester, container) async {
    container.read(plannerViewProvider.notifier).setPeriod(PlanPeriod.month);
  });

  screenShot('s2_auto', route: '/planner', withoutPlan: true, prepare: (tester, _) async {
    await tester.tap(find.text(S.autoPlanTitle));
    await settleShot(tester, screen: 's2_auto');
  });

  screenShot('s2_templates', route: '/planner', prefs: _templatePrefs, prepare: (tester, _) async {
    await tester.tap(find.byTooltip(SS2.more));
    await settleShot(tester);
    await tester.tap(find.text(SS2.templates));
    await settleShot(tester);
  });

  screenShot('s2_picker', route: '/planner', prepare: (tester, container) async {
    container.read(plannerViewProvider.notifier).setPeriod(PlanPeriod.day);
    // The demo plan ends on the 20th: the 21st is free and has "add" buttons.
    for (var i = 0; i < 7; i++) {
      container.read(plannerViewProvider.notifier).shift(1);
    }
    await settleShot(tester);
    await tester.ensureVisible(find.text(SS2.addBreakfast));
    await settleShot(tester);
    await tester.tap(find.text(SS2.addBreakfast));
    await settleShot(tester);
  });

  screenShot('s2_view_only',
      route: '/planner', overrides: [canEditPlanProvider.overrideWithValue(false)]);

  screenShot('s2_week_large', route: '/planner', textScale: 1.3);
}
