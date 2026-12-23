import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/entry_id.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

PlanEntry entry({String recipe = 'borscht', int portions = 2, String? id}) => PlanEntry(
      date: DateTime.utc(2026, 10, 14),
      meal: MealType.dinner,
      recipeId: recipe,
      portions: portions,
      id: id,
    );

void main() {
  group('entry ids', () {
    test('a new entry gets a valid unique id', () {
      final ids = {for (var i = 0; i < 200; i++) entry().id};
      expect(ids, hasLength(200));
      for (final id in ids) {
        expect(isValidEntryId(id), isTrue, reason: id);
      }
    });

    test('ids that could break a document path are not valid', () {
      for (final bad in ['', 'a/b', 'a.b', 'a b', '..', 'x' * 41]) {
        expect(isValidEntryId(bad), isFalse, reason: '"$bad"');
      }
      expect(isValidEntryId(null), isFalse);
      expect(isValidEntryId('old-1a2b'), isTrue);
    });

    test('copyWith keeps the id', () {
      final e = entry();
      expect(e.copyWith(portions: 5).id, e.id);
    });

    test('the id survives save and load', () {
      final a = entry(), b = entry(recipe: 'syrnyky');
      final back = decodePlan(encodePlan([a, b]));
      expect(back.map((e) => e.id), [a.id, b.id]);
    });

    test('a plan saved without ids gets the same ids on every load', () {
      const old = '[{"date":"2026-10-14","meal":"dinner","recipe":"borscht","portions":2},'
          '{"date":"2026-10-14","meal":"dinner","recipe":"borscht","portions":2},'
          '{"date":"2026-10-15","meal":"lunch","recipe":"syrnyky","portions":3}]';
      final first = decodePlan(old).map((e) => e.id).toList();
      final second = decodePlan(old).map((e) => e.id).toList();
      expect(first, second);
      expect(first.toSet(), hasLength(3)); // identical entries still differ
      expect(first.every(isValidEntryId), isTrue);
    });

    test('a damaged or repeated id is replaced, the entries stay', () {
      const json = '[{"id":"same","date":"2026-10-14","meal":"dinner","recipe":"a","portions":2},'
          '{"id":"same","date":"2026-10-14","meal":"lunch","recipe":"b","portions":2},'
          '{"id":"bad/id","date":"2026-10-15","meal":"lunch","recipe":"c","portions":2}]';
      final list = decodePlan(json);
      expect(list, hasLength(3));
      expect(list.map((e) => e.id).toSet(), hasLength(3));
      expect(list.every((e) => isValidEntryId(e.id)), isTrue);
      expect(list.first.id, 'same');
    });
  });

  group('operations work by id', () {
    test('removing one of two identical dishes removes only that one', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(mealPlanProvider.future);
      final n = c.read(mealPlanProvider.notifier);
      final day = DateTime.utc(2026, 10, 14);
      await n.add(date: day, meal: MealType.dinner, recipeId: 'borscht');
      await n.add(date: day, meal: MealType.dinner, recipeId: 'borscht');
      final two = c.read(mealPlanProvider).value!.entries;
      expect(two.first.id, isNot(two.last.id));

      // An entry object from before a save still finds its entry by id.
      final copyOfFirst = two.first.copyWith(portions: 2);
      await n.remove(copyOfFirst);
      final left = c.read(mealPlanProvider).value!.entries;
      expect(left.map((e) => e.id), [two.last.id]);
    });

    test('ids are kept after a restart', () async {
      SharedPreferences.setMockInitialValues({});
      final c1 = ProviderContainer();
      await c1.read(mealPlanProvider.future);
      await c1.read(mealPlanProvider.notifier).add(
            date: DateTime.utc(2026, 10, 14),
            meal: MealType.lunch,
            recipeId: 'borscht',
          );
      final id = c1.read(mealPlanProvider).value!.entries.single.id;
      c1.dispose();

      final c2 = ProviderContainer();
      addTearDown(c2.dispose);
      expect((await c2.read(mealPlanProvider.future)).entries.single.id, id);
    });
  });
}
