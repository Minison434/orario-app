// R3: past days of the current week are never filled or changed by copying.
// Today is Wednesday 14 October 2026; Monday 12 and Tuesday 13 are past.
// Every test here must fail now and pass after the fix.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/data/week_templates_provider.dart';
import 'package:my_app/features/planner/domain/copy_week.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/week_template.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/shot_data.dart';

final _wed = DateTime.utc(2026, 10, 14);
final _sun = DateTime.utc(2026, 10, 18);
const _past = 'Нічого додавати: ці дні вже минули';

PlanEntry _e(int day, MealType meal, String recipeId, {int portions = 2}) => PlanEntry(
      date: DateTime.utc(2026, 10, day),
      meal: meal,
      recipeId: recipeId,
      portions: portions,
    );

/// Previous week (5-11 October) with one lunch on every day.
List<PlanEntry> _previousWeek() => [
      for (var d = 5; d <= 11; d++) _e(d, MealType.lunch, 'borscht'),
    ];

ProviderContainer _container({SeedData? seed, DateTime? today, List<PlanEntry> plan = const []}) {
  SharedPreferences.setMockInitialValues({'meal_plan_v1': encodePlan(plan)});
  final c = ProviderContainer(overrides: [
    appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
    todayProvider.overrideWithValue(today ?? _wed),
    if (seed != null) baseSeedProvider.overrideWith((ref) => seed),
  ]);
  addTearDown(c.dispose);
  return c;
}

Set<String> _ids(ProviderContainer c) =>
    {for (final e in c.read(mealPlanProvider).value!.entries) e.id};

void main() {
  group('providers', () {
    test('a) copy week, fill empty: nothing added on Monday and Tuesday', () async {
      final c = _container(plan: _previousWeek());
      await c.read(mealPlanProvider.future);

      await c
          .read(weekActionsProvider)
          .copyWeek(DateTime.utc(2026, 10, 5), _wed, WeekCopyMode.fillEmpty);

      final plan = c.read(mealPlanProvider).value!;
      expect(plan.entriesOn(DateTime.utc(2026, 10, 12)), isEmpty);
      expect(plan.entriesOn(DateTime.utc(2026, 10, 13)), isEmpty);
      expect(plan.entriesOn(DateTime.utc(2026, 10, 14)), isNotEmpty);
    });

    test('a) copy week, replace: past entries stay, only days from 14 are added', () async {
      final past = [
        _e(12, MealType.breakfast, 'oatmeal_apple'),
        _e(13, MealType.dinner, 'oatmeal_apple'),
      ];
      final c = _container(plan: [..._previousWeek(), ...past]);
      await c.read(mealPlanProvider.future);

      await c
          .read(weekActionsProvider)
          .copyWeek(DateTime.utc(2026, 10, 5), _wed, WeekCopyMode.replace);

      expect(_ids(c), containsAll({for (final e in past) e.id}),
          reason: 'записи минулих днів не мають зникати');
      final plan = c.read(mealPlanProvider).value!;
      expect(plan.entriesOn(DateTime.utc(2026, 10, 12)).length, 1);
      expect(plan.entriesOn(DateTime.utc(2026, 10, 13)).length, 1);
      expect(plan.entriesOn(DateTime.utc(2026, 10, 14)).length, 1);
    });

    test('b) replace with a source that has only Monday and Tuesday changes nothing', () async {
      final future = _e(15, MealType.lunch, 'borscht');
      final c = _container(plan: [
        _e(5, MealType.lunch, 'borscht'),
        _e(6, MealType.lunch, 'borscht'),
        _e(12, MealType.lunch, 'borscht'),
        future,
      ]);
      await c.read(mealPlanProvider.future);
      final before = _ids(c);

      final change = await c
          .read(weekActionsProvider)
          .copyWeek(DateTime.utc(2026, 10, 5), _wed, WeekCopyMode.replace);

      expect(change.isEmpty, isTrue);
      expect(_ids(c), before, reason: 'замінювати нічим, нічого не має зникати');
    });

    test('c) applying a template in replace mode keeps past days', () async {
      final seed = await loadShotSeed();
      final past = _e(12, MealType.breakfast, 'oatmeal_apple');
      final c = _container(seed: seed, plan: [past]);
      await c.read(mealPlanProvider.future);
      final template = WeekTemplate(id: 't1', name: 'Тиждень', dishes: [
        for (var wd = 1; wd <= 7; wd++)
          WeekDish(weekday: wd, meal: MealType.lunch, recipeId: 'borscht', portions: 2),
      ]);

      await c
          .read(weekActionsProvider)
          .applyWeekTemplate(template, _wed, WeekCopyMode.replace);

      expect(_ids(c), contains(past.id));
      final plan = c.read(mealPlanProvider).value!;
      expect(plan.entriesOn(DateTime.utc(2026, 10, 12)).length, 1);
      expect(plan.entriesOn(DateTime.utc(2026, 10, 13)), isEmpty);
      expect(plan.entriesOn(DateTime.utc(2026, 10, 14)).length, 1);
    });

    test('d) copy a day to Monday and Thursday: only Thursday gets the dishes', () async {
      final c = _container(plan: [
        _e(14, MealType.breakfast, 'oatmeal_apple'),
        _e(14, MealType.lunch, 'borscht'),
      ]);
      await c.read(mealPlanProvider.future);

      final added = await c
          .read(mealPlanProvider.notifier)
          .copyDay(_wed, [DateTime.utc(2026, 10, 12), DateTime.utc(2026, 10, 15)]);

      expect(added, isNotEmpty);
      expect({for (final e in added) e.date.day}, {15});
      final plan = c.read(mealPlanProvider).value!;
      expect(plan.entriesOn(DateTime.utc(2026, 10, 12)), isEmpty);
      expect(plan.entriesOn(DateTime.utc(2026, 10, 15)).length, 2);
    });
  });

  group('widgets', () {
    Future<void> launch(
      WidgetTester tester, {
      required DateTime today,
      List<PlanEntry> plan = const [],
      Map<String, Object> extra = const {},
    }) async {
      final seed = (await tester.runAsync(loadShotSeed))!;
      SharedPreferences.setMockInitialValues({
        'meal_plan_v1': encodePlan(plan),
        ...extra,
      });
      await tester.binding.setSurfaceSize(const Size(420, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(ProviderScope(
        overrides: [
          appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
          todayProvider.overrideWithValue(today),
          baseSeedProvider.overrideWith((ref) => seed),
        ],
        child: const OrarioApp(),
      ));
      await settle(tester);
    }

    testWidgets('e) template that would only fill past days says so', (tester) async {
      await launch(
        tester,
        today: _wed,
        extra: {
          'week_templates_v1': encodeWeekTemplates([
            WeekTemplate(id: 't1', name: 'Мій', dishes: [
              WeekDish(weekday: 1, meal: MealType.lunch, recipeId: 'borscht', portions: 2),
              WeekDish(weekday: 2, meal: MealType.lunch, recipeId: 'borscht', portions: 2),
            ]),
          ]),
        },
      );

      await tester.tap(find.text(S.planner).last);
      await settle(tester);
      await tester.tap(find.byTooltip(SS2.more));
      await settle(tester);
      await tester.tap(find.text(SS2.templates));
      await settle(tester);
      await tester.tap(find.text('Мій'));
      await settle(tester);
      await tester.tap(find.text(SS2.fillEmpty));
      await settle(tester);
      await tester.tap(find.text(SS2.apply));
      await settle(tester);

      expect(find.text(_past), findsOneWidget);
    });

    testWidgets('f) copy-day "other days of the week" on Wednesday counts 4 days', (tester) async {
      await launch(tester, today: _wed, plan: [
        _e(14, MealType.breakfast, 'oatmeal_apple'),
        _e(14, MealType.lunch, 'borscht'),
      ]);

      await tester.tap(find.text(S.planner).last);
      await settle(tester);
      await tester.tap(find.text(S.periodDay));
      await settle(tester);
      await tester.tap(find.text(S.copyDay));
      await settle(tester);

      expect(find.text(S.copyDaysCount(4)), findsOneWidget);
      expect(find.text(S.copyDaysCount(6)), findsNothing);
    });

    testWidgets('f) copy-day "other days of the week" on Sunday says the past days are gone',
        (tester) async {
      await launch(tester, today: _sun, plan: [_e(18, MealType.lunch, 'borscht')]);

      await tester.tap(find.text(S.planner).last);
      await settle(tester);
      await tester.tap(find.text(S.periodDay));
      await settle(tester);
      await tester.tap(find.text(S.copyDay));
      await settle(tester);
      await tester.tap(find.text(S.copyOtherDaysOfWeek));
      await settle(tester);

      expect(find.text(_past), findsOneWidget);
    });
  });
}

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}
