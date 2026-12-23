import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/presentation/date_labels.dart';
import 'package:shared_preferences/shared_preferences.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

ProviderContainer container({DateTime? today}) {
  final c = ProviderContainer(overrides: [
    if (today != null) todayProvider.overrideWithValue(today),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('plan codec', () {
    test('round trip keeps dates, meals, recipes and portions', () {
      final entries = [
        PlanEntry(date: d(2026, 10, 14), meal: MealType.lunch, recipeId: 'borscht', portions: 3),
        PlanEntry(date: d(2026, 12, 31), meal: MealType.snack, recipeId: 'syrnyky', portions: 1),
      ];
      final back = decodePlan(encodePlan(entries));
      expect(back, hasLength(2));
      expect(back[0].date, d(2026, 10, 14));
      expect(back[0].meal, MealType.lunch);
      expect(back[0].recipeId, 'borscht');
      expect(back[0].portions, 3);
      expect(back[1].date, d(2026, 12, 31));
    });

    test('empty, broken and partly broken data never crash', () {
      expect(decodePlan(null), isEmpty);
      expect(decodePlan(''), isEmpty);
      expect(decodePlan('not json'), isEmpty);
      expect(decodePlan('{"a":1}'), isEmpty);
      final partly = decodePlan('['
          '{"date":"2026-10-14","meal":"dinner","recipe":"a","portions":2},'
          '{"date":"bad","meal":"dinner","recipe":"a","portions":2},'
          '{"date":"2026-10-14","meal":"brunch","recipe":"a","portions":2},'
          '{"date":"2026-10-14","meal":"dinner","recipe":"a","portions":0},'
          '{"date":"2026-10-14","meal":"dinner","recipe":"a","portions":500}'
          ']');
      expect(partly, hasLength(1));
    });
  });

  group('planner view navigation', () {
    test('starts on the week of today', () {
      final c = container(today: d(2026, 10, 14));
      final v = c.read(plannerViewProvider);
      expect(v.period, PlanPeriod.week);
      expect(v.range.start, d(2026, 10, 12));
    });

    test('shift moves a day, a week or a month', () {
      final c = container(today: d(2026, 10, 31));
      final n = c.read(plannerViewProvider.notifier);

      n.setPeriod(PlanPeriod.day);
      n.shift(1);
      expect(c.read(plannerViewProvider).range.start, d(2026, 11, 1));
      n.shift(-2);
      expect(c.read(plannerViewProvider).range.start, d(2026, 10, 30));

      n.setPeriod(PlanPeriod.week);
      n.shift(1);
      expect(c.read(plannerViewProvider).range.start, d(2026, 11, 2));

      n.setPeriod(PlanPeriod.month);
      n.shift(1);
      expect(c.read(plannerViewProvider).range.start, d(2026, 12, 1));
      n.shift(1);
      expect(c.read(plannerViewProvider).range.start, d(2027, 1, 1));
      n.shift(-2);
      expect(c.read(plannerViewProvider).range.start, d(2026, 11, 1));
    });

    test('goToDay opens the day view and goToToday keeps the period', () {
      final c = container(today: d(2026, 10, 14));
      final n = c.read(plannerViewProvider.notifier);
      n.goToDay(DateTime(2026, 10, 20, 15));
      var v = c.read(plannerViewProvider);
      expect(v.period, PlanPeriod.day);
      expect(v.anchor, d(2026, 10, 20));
      n.goToToday();
      v = c.read(plannerViewProvider);
      expect(v.period, PlanPeriod.day);
      expect(v.anchor, d(2026, 10, 14));
    });
  });

  group('meal plan storage', () {
    test('add, change portions and remove are saved on the device', () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      expect((await c.read(mealPlanProvider.future)).entries, isEmpty);
      final n = c.read(mealPlanProvider.notifier);

      await n.add(date: d(2026, 10, 14), meal: MealType.dinner, recipeId: 'borscht');
      await n.add(date: d(2026, 10, 15), meal: MealType.lunch, recipeId: 'syrnyky', portions: 4);
      var entries = c.read(mealPlanProvider).value!.entries;
      expect(entries, hasLength(2));
      expect(entries[0].portions, 2); // default

      await n.setPortions(entries[0], 5);
      entries = c.read(mealPlanProvider).value!.entries;
      expect(entries[0].portions, 5);
      expect(entries[1].portions, 4);

      await n.setPortions(entries[0], 0); // ignored
      await n.setPortions(entries[0], 100); // ignored
      expect(c.read(mealPlanProvider).value!.entries[0].portions, 5);

      final prefs = await SharedPreferences.getInstance();
      expect(decodePlan(prefs.getString('meal_plan_v1')), hasLength(2));

      await n.remove(c.read(mealPlanProvider).value!.entries[1]);
      expect(c.read(mealPlanProvider).value!.entries, hasLength(1));
      expect(decodePlan(prefs.getString('meal_plan_v1')), hasLength(1));
    });

    test('a saved plan is restored on the next start', () async {
      SharedPreferences.setMockInitialValues({
        'meal_plan_v1': encodePlan([
          PlanEntry(date: d(2026, 10, 14), meal: MealType.dinner, recipeId: 'borscht', portions: 2),
        ]),
      });
      final c = container();
      final plan = await c.read(mealPlanProvider.future);
      expect(plan.entries.single.recipeId, 'borscht');
    });
  });

  group('labels', () {
    test('range titles for day, week and month', () {
      expect(rangeTitle(PlanPeriod.day, DateRange.day(d(2026, 10, 14))), '14 жовтня 2026');
      expect(rangeTitle(PlanPeriod.week, DateRange.week(d(2026, 10, 14))), '12–18 жовтня 2026');
      expect(rangeTitle(PlanPeriod.week, DateRange.week(d(2026, 12, 31))),
          '28 грудня 2026 – 3 січня 2027');
      expect(rangeTitle(PlanPeriod.month, DateRange.month(d(2026, 10, 14))), 'Жовтень 2026');
    });

    test('weekday names', () {
      expect(weekdayFull(d(2026, 10, 12)), 'Понеділок');
      expect(weekdayFull(d(2026, 10, 18)), 'Неділя');
    });
  });
}
