import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/copy_day.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/meal_suitability.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime d(int day) => DateTime.utc(2026, 10, day); // October 2026: the 1st is a Thursday

PlanEntry e(int day, MealType meal, String id, [int portions = 2]) =>
    PlanEntry(date: d(day), meal: meal, recipeId: id, portions: portions);

Recipe recipe(List<RecipeCategory> cats) => Recipe(
      id: 'x',
      title: 'X',
      servings: 1,
      minutes: 1,
      ingredients: const [],
      steps: const ['s'],
      categories: cats,
    );

void main() {
  group('copyTargets', () {
    test('other days of the week: Monday to Sunday without the source', () {
      final t = copyTargets(CopyScope.otherDaysOfWeek, d(14)); // a Wednesday
      expect(t, [d(12), d(13), d(15), d(16), d(17), d(18)]);
    });

    test('same weekday of the month: every Wednesday of October except the 14th', () {
      expect(copyTargets(CopyScope.sameWeekdayOfMonth, d(14)), [d(7), d(21), d(28)]);
    });

    test('other days of the month: 30 days, none is the source', () {
      final t = copyTargets(CopyScope.otherDaysOfMonth, d(14));
      expect(t.length, 30);
      expect(t.contains(d(14)), isFalse);
      expect(t.first, d(1));
      expect(t.last, d(31));
    });
  });

  group('entriesToCopy', () {
    final plan = MealPlan([
      e(14, MealType.breakfast, 'oatmeal', 2),
      e(14, MealType.lunch, 'borscht', 4),
      e(15, MealType.lunch, 'borscht', 3), // already there
      e(15, MealType.dinner, 'pasta', 1), // other dish, stays
    ]);

    test('adds the dishes to the target days, keeping meal and portions', () {
      final added = entriesToCopy(plan, d(14), [d(16)]);
      expect(added.map((x) => '${x.date.day} ${x.meal.name} ${x.recipeId} ${x.portions}'),
          ['16 breakfast oatmeal 2', '16 lunch borscht 4']);
    });

    test('does not double a dish that is already planned for the same meal', () {
      final added = entriesToCopy(plan, d(14), [d(15)]);
      expect(added.map((x) => x.recipeId), ['oatmeal']); // borscht lunch exists
    });

    test('ignores the source day and repeated dates; empty source adds nothing', () {
      expect(entriesToCopy(plan, d(14), [d(14)]), isEmpty);
      expect(entriesToCopy(plan, d(14), [d(16), d(16)]).length, 2);
      expect(entriesToCopy(plan, d(20), [d(21)]), isEmpty);
    });
  });

  group('MealPlanNotifier copy and undo', () {
    test('copies to other days and removes exactly the copies on undo', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer(overrides: [todayProvider.overrideWithValue(d(1))]);
      addTearDown(c.dispose);
      await c.read(mealPlanProvider.future);
      final n = c.read(mealPlanProvider.notifier);
      await n.add(date: d(14), meal: MealType.lunch, recipeId: 'borscht', portions: 4);
      await n.add(date: d(16), meal: MealType.dinner, recipeId: 'pasta');

      final added = await n.copyDay(d(14), copyTargets(CopyScope.otherDaysOfWeek, d(14)));
      expect(added.length, 6);
      expect(c.read(mealPlanProvider).value!.entries.length, 8);
      expect(c.read(mealPlanProvider).value!.entriesOn(d(18)).single.portions, 4);

      // A second copy adds nothing new.
      expect(await n.copyDay(d(14), copyTargets(CopyScope.otherDaysOfWeek, d(14))), isEmpty);

      await n.removeEntries(added);
      final left = c.read(mealPlanProvider).value!.entries;
      expect(left.length, 2);
      expect(left.map((x) => x.recipeId).toSet(), {'borscht', 'pasta'});
      // Saved on the device.
      expect((await SharedPreferences.getInstance()).getString('meal_plan_v1'), isNotNull);
    });
  });

  group('suitsMeal', () {
    test('dishes are matched to meals by category', () {
      expect(suitsMeal(MealType.breakfast, recipe([RecipeCategory.breakfast])), isTrue);
      expect(suitsMeal(MealType.breakfast, recipe([RecipeCategory.soups])), isFalse);
      expect(suitsMeal(MealType.lunch, recipe([RecipeCategory.soups])), isTrue);
      expect(suitsMeal(MealType.snack, recipe([RecipeCategory.desserts, RecipeCategory.home])), isTrue);
      expect(suitsMeal(MealType.dinner, recipe([RecipeCategory.desserts])), isFalse);
      expect(suitsMeal(MealType.dinner, recipe(const [])), isFalse);
    });
  });
}
