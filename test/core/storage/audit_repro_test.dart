// Repro tests for the storage audit (D1, D3, D4, E6).
// Each test asserts the CORRECT behaviour, so it FAILS on the current code
// and passes after the fix.

import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:my_app/features/collections/data/collections_provider.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/planner/data/local_plan_store.dart';
import 'package:my_app/features/planner/data/week_templates_provider.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/saved/data/saved_recipes.dart';
import 'package:my_app/features/settings/presentation/theme_mode_provider.dart';
import 'package:my_app/features/shopping/data/extra_items_provider.dart';
import 'package:my_app/features/shopping/data/local_checked_store.dart';
import 'package:my_app/features/shopping/domain/extra_items.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _broken = '{broken';

/// True when some preference key still holds exactly [raw].
bool keepsRaw(SharedPreferences prefs, String raw) =>
    prefs.getKeys().any((k) => prefs.get(k) == raw);

ProviderContainer makeContainer() {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  return container;
}

/// Lets pending futures finish.
Future<void> pumpFutures() async {
  for (var i = 0; i < 5; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

void main() {
  // ---------------------------------------------------------------- D1
  group('D1 broken JSON is overwritten forever', () {
    test('D1 plan: broken meal_plan_v1 is kept after save', () async {
      SharedPreferences.setMockInitialValues({'meal_plan_v1': _broken});
      final prefs = await SharedPreferences.getInstance();

      const store = LocalPlanStore();
      await store.watch().first;
      await store.save([
        PlanEntry(date: DateTime(2026, 12, 22), meal: MealType.dinner, recipeId: 'r1', portions: 2),
      ]);

      expect(keepsRaw(prefs, _broken), isTrue, reason: 'broken raw JSON was overwritten');
    });

    test('D1 family: broken family_v1 is kept after add', () async {
      SharedPreferences.setMockInitialValues({'family_v1': _broken});
      final prefs = await SharedPreferences.getInstance();

      final container = makeContainer();
      await container.read(familyProvider.future);
      await container.read(familyProvider.notifier).add(FamilyMember.of('m1', MemberType.adult, name: 'Ann'));

      expect(keepsRaw(prefs, _broken), isTrue, reason: 'broken raw JSON was overwritten');
    });

    test('D1 family partial: raw with unknown member type is kept after add', () async {
      const raw =
          '[{"id":"m1","type":"adult","percent":100,"kcal":2000},'
          '{"id":"m2","type":"alien","percent":100,"kcal":2000}]';
      SharedPreferences.setMockInitialValues({'family_v1': raw});
      final prefs = await SharedPreferences.getInstance();

      final container = makeContainer();
      await container.read(familyProvider.future);
      await container.read(familyProvider.notifier).add(FamilyMember.of('m3', MemberType.child, name: 'Bob'));

      expect(keepsRaw(prefs, raw), isTrue, reason: 'family_v1 with unknown member "alien" was overwritten');
    });

    test('D1 saved: broken saved_recipes_v1 is kept after toggle', () async {
      SharedPreferences.setMockInitialValues({'saved_recipes_v1': _broken});
      final prefs = await SharedPreferences.getInstance();

      final container = makeContainer();
      await container.read(savedRecipesProvider.future);
      await container.read(savedRecipesProvider.notifier).toggle('a');

      expect(keepsRaw(prefs, _broken), isTrue, reason: 'broken raw JSON was overwritten');
    });

    test('D1 extras: broken shopping_extras_v1 is kept after add', () async {
      SharedPreferences.setMockInitialValues({'shopping_extras_v1': _broken});
      final prefs = await SharedPreferences.getInstance();

      final container = makeContainer();
      await container.read(extraItemsProvider.future);
      await container.read(extraItemsProvider.notifier).add('Bread');

      expect(keepsRaw(prefs, _broken), isTrue, reason: 'broken raw JSON was overwritten');
    });
  });

  // ---------------------------------------------------------------- D3
  group('D3 write before load finished starts from empty list', () {
    test('D3 saved: toggle before load keeps the old item', () async {
      SharedPreferences.setMockInitialValues({'saved_recipes_v1': jsonEncode(['a'])});
      final prefs = await SharedPreferences.getInstance();

      final container = makeContainer();
      await container.read(savedRecipesProvider.notifier).toggle('b');

      final stored = parseSaved(prefs.getString('saved_recipes_v1'));
      expect(stored, containsAll(<String>['a', 'b']), reason: 'stored list: $stored');
    });

    test('D3 family: add before load keeps the old member', () async {
      final old = FamilyMember.of('m1', MemberType.adult, name: 'Old');
      final added = FamilyMember.of('m2', MemberType.child, name: 'New');
      SharedPreferences.setMockInitialValues({'family_v1': encodeFamily([old])});
      final prefs = await SharedPreferences.getInstance();

      final container = makeContainer();
      await container.read(familyProvider.notifier).add(added);

      final stored = decodeFamily(prefs.getString('family_v1')).map((m) => m.id).toList();
      expect(stored, containsAll(<String>['m1', 'm2']), reason: 'stored ids: $stored');
    });

    test('D3 extras: add before load keeps the old item', () async {
      const old = ExtraItem(id: 'x1', title: 'Milk');
      SharedPreferences.setMockInitialValues({'shopping_extras_v1': encodeExtras([old])});
      final prefs = await SharedPreferences.getInstance();

      final container = makeContainer();
      await container.read(extraItemsProvider.notifier).add('Bread');

      final stored = parseExtras(prefs.getString('shopping_extras_v1')).map((i) => i.title).toList();
      expect(stored, containsAll(<String>['Milk', 'Bread']), reason: 'stored titles: $stored');
    });
  });

  // ---------------------------------------------------------------- D4
  group('D4 grows forever', () {
    test('D4 plan: entries 500 days old are dropped on save', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final now = DateTime.now();
      final old = PlanEntry(
        date: now.subtract(const Duration(days: 500)),
        meal: MealType.lunch,
        recipeId: 'old',
        portions: 2,
      );
      final today = PlanEntry(date: now, meal: MealType.dinner, recipeId: 'today', portions: 2);

      await const LocalPlanStore().save([old, today]);

      final stored = decodePlan(prefs.getString('meal_plan_v1'));
      expect(stored.map((e) => e.id).toList(), [today.id],
          reason: 'stored recipes: ${stored.map((e) => e.recipeId).toList()}');
    });

    test('D4 checked: mark of a period that ended 100+ days ago is removed', () async {
      final now = DateTime.now();
      final oldMark = '${_ymd(now.subtract(const Duration(days: 120)))}-'
          '${_ymd(now.subtract(const Duration(days: 100)))}|flour|g';
      final todayMark = '${_ymd(now)}-${_ymd(now.add(const Duration(days: 6)))}|milk|ml';
      SharedPreferences.setMockInitialValues({
        'shopping_checked_v1': [oldMark],
      });
      final prefs = await SharedPreferences.getInstance();

      await const LocalCheckedStore().setChecked(todayMark, true);

      final stored = prefs.getStringList('shopping_checked_v1') ?? const <String>[];
      expect(stored, isNot(contains(oldMark)), reason: 'stored marks: $stored');
      expect(stored, contains(todayMark));
    });
  });

  // ---------------------------------------------------------------- collections / week templates
  group('damaged collections and week templates are kept', () {
    test('collections: broken recipe_collections_v1 is kept after create', () async {
      SharedPreferences.setMockInitialValues({'recipe_collections_v1': _broken});
      final prefs = await SharedPreferences.getInstance();

      final container = makeContainer();
      await container.read(collectionsProvider.future);
      await container.read(collectionsProvider.notifier).create('Soup');

      expect(keepsRaw(prefs, _broken), isTrue, reason: 'broken raw JSON was overwritten');
    });

    test('week templates: broken week_templates_v1 is kept after remove', () async {
      SharedPreferences.setMockInitialValues({'week_templates_v1': _broken});
      final prefs = await SharedPreferences.getInstance();

      final container = makeContainer();
      await container.read(weekTemplatesProvider.future);
      await container.read(weekTemplatesProvider.notifier).remove('missing');

      expect(keepsRaw(prefs, _broken), isTrue, reason: 'broken raw JSON was overwritten');
    });
  });

  // ---------------------------------------------------------------- E6
  test('E6 theme mode survives restart', () async {
    SharedPreferences.setMockInitialValues({});

    final container1 = makeContainer();
    container1.read(themeModeProvider.notifier).set(ThemeMode.dark);
    await pumpFutures();

    final container2 = makeContainer();
    container2.read(themeModeProvider);
    await pumpFutures();

    expect(container2.read(themeModeProvider), ThemeMode.dark);
  });
}
