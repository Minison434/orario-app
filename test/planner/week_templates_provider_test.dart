import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/budget/domain/budget_store.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
import 'package:my_app/features/family_group/data/group_providers.dart';
import 'package:my_app/features/family_group/data/in_memory_group_repository.dart';
import 'package:my_app/features/family_group/domain/family_group.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/data/week_templates_provider.dart';
import 'package:my_app/features/planner/domain/copy_week.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/plan_store.dart';
import 'package:my_app/features/planner/domain/shareable_recipe.dart';
import 'package:my_app/features/planner/domain/week_template.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/shopping/domain/checked_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

// October 2026: the 5th is a Monday.
DateTime oct(int day) => DateTime.utc(2026, 10, day);

PlanEntry e(
  DateTime date,
  MealType meal,
  String recipe, {
  int portions = 2,
  String? batch,
  String? id,
}) =>
    PlanEntry(
      date: date,
      meal: meal,
      recipeId: recipe,
      portions: portions,
      batchId: batch,
      id: id,
    );

WeekDish dish(
  int weekday,
  MealType meal,
  String recipe, {
  int portions = 2,
  String? group,
}) =>
    WeekDish(
      weekday: weekday,
      meal: meal,
      recipeId: recipe,
      portions: portions,
      group: group,
    );

Recipe recipe(String id) => Recipe(
      id: id,
      title: id,
      servings: 1,
      minutes: 1,
      ingredients: const [],
      steps: const ['s'],
      categories: const [],
    );

/// Stored plan entries as text, ids included, sorted for comparison.
List<String> keys(List<PlanEntry> list) => [for (final x in list) encodePlan([x])]..sort();

/// A plan store that starts with [initial] and records every save.
class RecordingStore implements PlanStore {
  RecordingStore(this.initial);

  final List<PlanEntry> initial;
  final saved = <List<PlanEntry>>[];

  @override
  Stream<List<PlanEntry>> watch() => Stream.value(initial);

  @override
  Future<void> save(List<PlanEntry> entries) async => saved.add(entries);
}

class _GroupFactory implements GroupDataFactory {
  _GroupFactory(this.store);

  final PlanStore store;

  @override
  PlanStore plan(String groupId) => store;

  @override
  BudgetStore budget(String groupId) => const BlockedBudgetStore();

  @override
  CheckedStore checked(String groupId) => const BlockedCheckedStore();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('stored JSON', () {
    test('encode then decode keeps every field', () {
      final list = [
        WeekTemplate(id: 'aa1', name: 'Week A', dishes: [
          dish(1, MealType.lunch, 'soup', portions: 3),
          dish(3, MealType.lunch, 'stew', group: '1'),
          dish(5, MealType.lunch, 'stew', group: '1'),
        ]),
        WeekTemplate(id: 'bb2', name: 'Week B', dishes: [
          dish(7, MealType.dinner, 'pie', portions: 99),
        ]),
      ];
      final back = decodeWeekTemplates(encodeWeekTemplates(list));
      expect(back.map((t) => t.id), ['aa1', 'bb2']);
      expect(back.map((t) => t.name), ['Week A', 'Week B']);
      expect(back[0].dishes, list[0].dishes);
      expect(back[1].dishes, list[1].dishes);
    });

    test('broken or foreign data gives an empty list', () {
      for (final json in <String?>[
        null,
        '',
        '{not json',
        '[]',
        '"text"',
        '{"version":2,"templates":[]}',
        '{"templates":[]}',
        '{"version":1,"templates":"x"}',
      ]) {
        expect(decodeWeekTemplates(json), isEmpty, reason: '$json');
      }
    });

    test('a broken template or dish is skipped, the others stay', () {
      final good = {'day': 1, 'meal': 'lunch', 'recipe': 'soup', 'portions': 2};
      final json = jsonEncode({
        'version': 1,
        'templates': [
          {
            'id': 'ok1',
            'name': 'Good',
            'dishes': [
              good,
              {'day': 8, 'meal': 'lunch', 'recipe': 'soup', 'portions': 2},
              {'day': 2, 'meal': 'brunch', 'recipe': 'soup', 'portions': 2},
              {'day': 2, 'meal': 'lunch', 'recipe': '', 'portions': 2},
              {'day': 2, 'meal': 'lunch', 'recipe': 'soup', 'portions': 0},
              {'day': 2, 'meal': 'lunch', 'recipe': 'soup', 'portions': 100},
              {'day': 2, 'meal': 'lunch', 'recipe': 'soup', 'portions': 2, 'batch': 5},
            ],
          },
          {'id': 'bad id!', 'name': 'Bad id', 'dishes': [good]},
          {'id': 'ok2', 'name': '   ', 'dishes': [good]},
          {'id': 'ok3', 'name': 'Not a list', 'dishes': 'oops'},
          {
            'id': 'ok4',
            'name': 'Nothing valid',
            'dishes': [
              {'day': 9, 'meal': 'lunch', 'recipe': 'x', 'portions': 2},
            ],
          },
          {'id': 'ok1', 'name': 'Duplicate', 'dishes': [good]},
          {
            'id': 'ok5',
            'name': 'Last',
            'dishes': [
              {'day': 7, 'meal': 'dinner', 'recipe': 'pie', 'portions': 99},
            ],
          },
        ],
      });
      final back = decodeWeekTemplates(json);
      expect(back.map((t) => t.id), ['ok1', 'ok5']);
      expect(back.first.dishes, [dish(1, MealType.lunch, 'soup')]);
      expect(back.last.dishes, [dish(7, MealType.dinner, 'pie', portions: 99)]);
    });

    test('at most maxWeekTemplates templates are read', () {
      final many = [
        for (var i = 0; i < 25; i++)
          {
            'id': 'tp$i',
            'name': 'T$i',
            'dishes': [
              {'day': 1, 'meal': 'lunch', 'recipe': 'soup', 'portions': 2},
            ],
          },
      ];
      final back = decodeWeekTemplates(jsonEncode({'version': 1, 'templates': many}));
      expect(back, hasLength(maxWeekTemplates));
    });
  });

  group('saving templates', () {
    final plan = MealPlan([
      e(oct(5), MealType.lunch, 'soup', id: 'q1'),
      e(oct(7), MealType.dinner, 'pie', batch: 'B', id: 'q2'),
    ]);

    test('save from a week, rename and remove are persisted', () async {
      final c1 = ProviderContainer(overrides: [todayProvider.overrideWithValue(oct(1))]);
      addTearDown(c1.dispose);
      await c1.read(weekTemplatesProvider.future);
      final n = c1.read(weekTemplatesProvider.notifier);

      final a = await n.saveFromWeek(plan, oct(7), 'First');
      final b = await n.saveFromWeek(plan, oct(7), 'Second');
      expect(a.error, isNull);
      expect(a.template!.name, 'First');

      expect(await n.rename(b.template!.id, '  Renamed\nweek '), isTrue);
      expect(await n.rename(b.template!.id, ''), isFalse);
      expect(await n.rename('nope', 'X'), isFalse);
      await n.remove(a.template!.id);
      expect(c1.read(weekTemplatesProvider).value!.map((t) => t.name), ['Renamed week']);

      final c2 = ProviderContainer(overrides: [todayProvider.overrideWithValue(oct(1))]);
      addTearDown(c2.dispose);
      final loaded = await c2.read(weekTemplatesProvider.future);
      expect(loaded.map((t) => t.name), ['Renamed week']);
      expect(loaded.single.dishes, [
        dish(1, MealType.lunch, 'soup'),
        dish(3, MealType.dinner, 'pie'),
      ]);
    });

    test('checks: bad name, empty week, then the limit', () async {
      final c = ProviderContainer(overrides: [todayProvider.overrideWithValue(oct(1))]);
      addTearDown(c.dispose);
      await c.read(weekTemplatesProvider.future);
      final n = c.read(weekTemplatesProvider.notifier);

      expect((await n.saveFromWeek(plan, oct(7), '')).error, TemplateSaveError.badName);
      expect((await n.saveFromWeek(plan, oct(19), 'Empty')).error, TemplateSaveError.emptyWeek);
      for (var i = 0; i < maxWeekTemplates; i++) {
        expect((await n.saveFromWeek(plan, oct(7), 'T$i')).error, isNull);
      }
      expect((await n.saveFromWeek(plan, oct(7), 'Extra')).error, TemplateSaveError.tooMany);
      expect(c.read(weekTemplatesProvider).value!, hasLength(maxWeekTemplates));
    });
  });

  group('WeekActions on the personal plan', () {
    final initial = [
      e(oct(5), MealType.breakfast, 'oat', id: 's1'),
      e(oct(6), MealType.lunch, 'borscht', id: 's2'),
      e(oct(12), MealType.breakfast, 'egg', id: 't1'),
    ];

    test('fill empty copy saves once, undo restores the same entries and ids', () async {
      final store = RecordingStore(initial);
      final c = ProviderContainer(overrides: [todayProvider.overrideWithValue(oct(1)), planStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      final before = await c.read(mealPlanProvider.future);

      final actions = c.read(weekActionsProvider);
      final change = await actions.copyWeek(oct(5), oct(12), WeekCopyMode.fillEmpty);
      expect(change.added.map((x) => x.recipeId), ['borscht']);
      expect(store.saved, hasLength(1));

      await actions.undo(change);
      expect(store.saved, hasLength(2));
      expect(keys(c.read(mealPlanProvider).value!.entries), keys(before.entries));
    });

    test('replace copy saves once, undo brings back the replaced entry with its id', () async {
      final store = RecordingStore(initial);
      final c = ProviderContainer(overrides: [todayProvider.overrideWithValue(oct(1)), planStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      final before = await c.read(mealPlanProvider.future);

      final actions = c.read(weekActionsProvider);
      final change = await actions.copyWeek(oct(5), oct(12), WeekCopyMode.replace);
      expect(change.removed.map((x) => x.id), ['t1']);
      expect(store.saved, hasLength(1));
      expect(store.saved.single.any((x) => x.id == 't1'), isFalse);

      await actions.undo(change);
      expect(store.saved, hasLength(2));
      expect(keys(c.read(mealPlanProvider).value!.entries), keys(before.entries));
    });

    test('applyWeekTemplate skips missing recipes and saves once', () async {
      final store = RecordingStore([]);
      final c = ProviderContainer(overrides: [todayProvider.overrideWithValue(oct(1)), 
        planStoreProvider.overrideWithValue(store),
        seedDataProvider.overrideWith((ref) async => SeedData(
              ingredients: const {},
              recipes: [recipe('oat'), recipe('borscht')],
              prices: const [],
            )),
      ]);
      addTearDown(c.dispose);
      await c.read(mealPlanProvider.future);

      final template = WeekTemplate(id: 'tp', name: 'T', dishes: [
        dish(1, MealType.breakfast, 'oat'),
        dish(2, MealType.lunch, 'ghost'),
        dish(3, MealType.lunch, 'borscht'),
      ]);
      final r = await c
          .read(weekActionsProvider)
          .applyWeekTemplate(template, oct(12), WeekCopyMode.fillEmpty);
      expect(r.missingRecipes, 1);
      expect(r.change.added.map((x) => x.recipeId), ['oat', 'borscht']);
      expect(store.saved, hasLength(1));
    });

    test('a template with only missing recipes saves nothing in replace mode', () async {
      final store = RecordingStore(initial);
      final c = ProviderContainer(overrides: [todayProvider.overrideWithValue(oct(1)), 
        planStoreProvider.overrideWithValue(store),
        seedDataProvider.overrideWith((ref) async => const SeedData(
              ingredients: {},
              recipes: [],
              prices: [],
            )),
      ]);
      addTearDown(c.dispose);
      await c.read(mealPlanProvider.future);

      final template = WeekTemplate(id: 'g', name: 'G', dishes: [
        dish(1, MealType.breakfast, 'ghost'),
      ]);
      final r = await c
          .read(weekActionsProvider)
          .applyWeekTemplate(template, oct(12), WeekCopyMode.replace);
      expect(r.change.isEmpty, isTrue);
      expect(store.saved, isEmpty);
    });
  });

  group('group scope', () {
    Future<ProviderContainer> groupContainer(
      InMemoryGroupRepository repo,
      PlanStore store,
      String uid,
    ) async {
      final c = ProviderContainer(overrides: [todayProvider.overrideWithValue(oct(1)), 
        familyGroupRepositoryProvider.overrideWithValue(repo),
        groupDataFactoryProvider.overrideWithValue(_GroupFactory(store)),
        authUserProvider.overrideWith((ref) => Stream.value(AuthUser(uid: uid))),
      ]);
      addTearDown(c.dispose);
      c.listen(dataScopeProvider, (_, _) {});
      c.listen(myGroupProvider, (_, _) {});
      c.listen(canEditPlanProvider, (_, _) {});
      c.listen(mealPlanProvider, (_, _) {});
      // wait for the role and the plan, a fixed pause is not enough on a busy PC
      for (var i = 0; i < 300; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        final plan = c.read(mealPlanProvider);
        if (c.read(myGroupProvider).value != null && plan.hasValue && !plan.isLoading) break;
      }
      return c;
    }

    final shared = [e(oct(5), MealType.lunch, 'soup', id: 'g1')];

    for (final role in [GroupRole.guest, GroupRole.child]) {
      test('a ${role.name} cannot change the shared plan and nothing is saved', () async {
        final repo = InMemoryGroupRepository();
        await repo.createGroup('boss');
        final inv = await repo.invite('boss', role);
        await repo.acceptInvitation('me', inv.id);
        final store = RecordingStore(shared);
        final c = await groupContainer(repo, store, 'me');

        await expectLater(
          Future.sync(() => c
              .read(weekActionsProvider)
              .copyWeek(oct(5), oct(12), WeekCopyMode.fillEmpty)),
          throwsA(isA<PlanReadOnlyException>()),
        );
        expect(store.saved, isEmpty);
      });
    }

    test('a member copies the week with exactly one save', () async {
      final repo = InMemoryGroupRepository();
      await repo.createGroup('boss');
      final inv = await repo.invite('boss', GroupRole.member);
      await repo.acceptInvitation('me', inv.id);
      final store = RecordingStore(shared);
      final c = await groupContainer(repo, store, 'me');

      final change = await c
          .read(weekActionsProvider)
          .copyWeek(oct(5), oct(12), WeekCopyMode.fillEmpty);
      expect(change.added, hasLength(1));
      expect(store.saved, hasLength(1));
    });

    test('an own recipe in the shared plan is refused and nothing changes', () async {
      final repo = InMemoryGroupRepository();
      await repo.createGroup('me');
      final store = RecordingStore([e(oct(5), MealType.lunch, 'own_17', id: 'o1')]);
      final c = await groupContainer(repo, store, 'me');
      expect(isShareableRecipeId('own_17'), isFalse);

      await expectLater(
        Future.sync(() => c
            .read(weekActionsProvider)
            .copyWeek(oct(5), oct(12), WeekCopyMode.fillEmpty)),
        throwsA(isA<OwnRecipeNotSharedException>()),
      );
      expect(store.saved, isEmpty);
      expect(c.read(mealPlanProvider).value!.entries.single.id, 'o1');
    });
  });
}
