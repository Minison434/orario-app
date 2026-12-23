import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/backup/data/backup_service.dart';
import 'package:my_app/features/backup/domain/backup.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _service = BackupService();

PlanEntry _entry(String id, String date, [MealType meal = MealType.lunch]) => PlanEntry(
      date: DateTime.parse('${date}T00:00:00Z'),
      meal: meal,
      recipeId: 'r$id',
      portions: 1,
      id: id,
    );

String _file(Map<String, Object> data, {int version = 1}) => jsonEncode({
      'format': backupFormat,
      'version': version,
      'createdAt': '2026-12-01T10:00:00Z',
      'data': data,
    });

Future<BackupError> _refusal(String source) async {
  try {
    await _service.restore(source);
  } on BackupException catch (e) {
    return e.error;
  }
  fail('restore did not refuse the file');
}

Future<Map<String, Object?>> _deviceSnapshot() async {
  final prefs = await SharedPreferences.getInstance();
  return {for (final k in prefs.getKeys()) k: prefs.get(k)};
}

void main() {
  group('round trip', () {
    test('every backed-up key comes back, excluded keys do not', () async {
      final originals = <String, Object>{
        'own_recipes_v1': '[{"id":"own1","title":"Борщ"}]',
        'saved_recipes_v1': '[{"id":"s1"}]',
        'meal_plan_v1': encodePlan([_entry('a', '2026-01-05')]),
        'meal_plan_archive_v1': encodePlan([_entry('b', '2025-01-01', MealType.dinner)]),
        'family_v1': '[{"name":"Олена"}]',
        'shopping_extras_v1': '[]',
        'recipe_collections_v1': '{"c1":["r1"]}',
        'week_templates_v1': '{"t":1}',
        'food_prefs_v1': '{"vegan":true}',
        'portion_profile_v1': '{"n":2}',
        'shopping_checked_v1': <String>['20260101-20260107|milk', 'bread'],
        'kcal_goal_v1': 2000,
        'budget_base_kopecks': 100000,
        'budget_day_kopecks': 5000,
        'budget_week_kopecks': 30000,
        'budget_month_kopecks': 120000,
        'rating_r1': 4,
        'rating_r2': 5,
        'budget_base_period': 'month',
        'selected_chain_v1': 'atb',
        'theme_mode_v1': 'dark',
        // one corrupt slot on the device
        'shopping_extras_v1_corrupt': 'broken{',
      };
      final excluded = <String, Object>{
        'user_location_v1': '{"lat":50.4501,"lng":30.5234}',
        'location_prompt_seen_v1': true,
        'legal_accepted_version': '2',
        'legal_accepted_at': '2026-01-01',
        'onboarding_done_v1': true,
      };

      SharedPreferences.setMockInitialValues({...originals, ...excluded});
      final text = await _service.create();
      expect(text.contains('50.4501'), isFalse);
      expect(text.contains('30.5234'), isFalse);

      SharedPreferences.setMockInitialValues({});
      await _service.restore(text);

      final prefs = await SharedPreferences.getInstance();
      for (final e in originals.entries) {
        expect(prefs.get(e.key), equals(e.value), reason: e.key);
      }
      for (final k in excluded.keys) {
        expect(prefs.get(k), isNull, reason: k);
      }
    });
  });

  group('refusals write nothing', () {
    final bad = <String, String>{
      'not json': 'not json',
      'json without format': '{"a":1}',
      'version 2': _file({'kcal_goal_v1': 2500}, version: 2),
      'wrong type for one key': _file({
        'kcal_goal_v1': 2500,
        'theme_mode_v1': 'dark',
        'budget_base_kopecks': '12',
      }),
    };

    for (final entry in bad.entries) {
      test('refuses: ${entry.key}', () async {
        SharedPreferences.setMockInitialValues({'kcal_goal_v1': 1500, 'theme_mode_v1': 'light'});
        final before = await _deviceSnapshot();
        final error = await _refusal(entry.value);
        expect(error, isNot(BackupError.tooLarge));
        expect(await _deviceSnapshot(), equals(before));
      });
    }

    test('error kinds are right', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await _refusal('not json'), BackupError.notABackup);
      expect(await _refusal('{"a":1}'), BackupError.notABackup);
      expect(await _refusal(_file({'kcal_goal_v1': 2500}, version: 2)), BackupError.newerVersion);
      expect(
        await _refusal(_file({'kcal_goal_v1': 2500, 'budget_base_kopecks': '12'})),
        BackupError.damaged,
      );
      expect(await _refusal('x' * (maxBackupLength + 1)), BackupError.tooLarge);
    });

    test('too large file is refused with nothing written', () async {
      SharedPreferences.setMockInitialValues({'kcal_goal_v1': 1500});
      final before = await _deviceSnapshot();
      expect(await _refusal('x' * (maxBackupLength + 1)), BackupError.tooLarge);
      expect(await _deviceSnapshot(), equals(before));
    });
  });

  test('unknown key and legal_accepted_version in the file are not written', () async {
    SharedPreferences.setMockInitialValues({});
    await _service.restore(_file({
      'unknown_key': 'v',
      'legal_accepted_version': '9',
      'user_location_v1': '{}',
      'kcal_goal_v1': 1800,
    }));
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get('kcal_goal_v1'), 1800);
    expect(prefs.get('unknown_key'), isNull);
    expect(prefs.get('legal_accepted_version'), isNull);
    expect(prefs.get('user_location_v1'), isNull);
  });

  test('restore keeps keys absent from the file and merges the plan archive', () async {
    final deviceArchive = encodePlan([_entry('d1', '2025-01-01'), _entry('s1', '2025-02-01')]);
    SharedPreferences.setMockInitialValues({
      'kcal_goal_v1': 2000,
      'theme_mode_v1': 'dark',
      'meal_plan_archive_v1': deviceArchive,
    });
    await _service.restore(_file({
      'meal_plan_archive_v1': encodePlan([
        _entry('s1', '2025-02-01', MealType.dinner),
        _entry('f1', '2025-03-01'),
      ]),
      'shopping_checked_v1': <String>['a'],
    }));

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.get('kcal_goal_v1'), 2000);
    expect(prefs.get('theme_mode_v1'), 'dark');
    expect(prefs.get('shopping_checked_v1'), <String>['a']);

    final merged = decodePlan(prefs.getString('meal_plan_archive_v1'));
    expect(merged.map((e) => e.id).toSet(), {'d1', 's1', 'f1'});
    final s1 = merged.firstWhere((e) => e.id == 's1');
    expect(s1.meal, MealType.dinner);
  });

  test('damaged main value on the device survives create() and restore works', () async {
    SharedPreferences.setMockInitialValues({'own_recipes_v1': 'not json'});
    final text = await _service.create();
    final data = (jsonDecode(text) as Map<String, dynamic>)['data'] as Map<String, dynamic>;
    expect(data['own_recipes_v1_corrupt'], 'not json');
    expect(data.containsKey('own_recipes_v1'), isFalse);

    SharedPreferences.setMockInitialValues({});
    await _service.restore(text);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('own_recipes_v1_corrupt'), 'not json');
    expect(prefs.get('own_recipes_v1'), isNull);
  });

  test('preview counts own recipes and distinct plan days', () {
    final text = _file({
      'own_recipes_v1': '[{"id":"a"},{"id":"b"}]',
      'meal_plan_v1': encodePlan([
        _entry('a', '2026-01-05'),
        _entry('b', '2026-01-05', MealType.dinner),
        _entry('c', '2026-01-06'),
      ]),
      'meal_plan_archive_v1': encodePlan([
        _entry('d', '2026-01-06'),
        _entry('e', '2025-12-31'),
      ]),
    });
    final preview = previewBackup(text);
    expect(preview.ownRecipes, 2);
    expect(preview.planDays, 3);
    expect(preview.createdAt, DateTime.parse('2026-12-01T10:00:00Z'));
  });

  test('cooking timers are device state: not backed up', () {
    expect(backupKeyFor('cooking_timers_v1'), isNull);
    expect(excludedKeys, contains('cooking_timers_v1'));
  });

  test('completeness: every preference key in lib/ is backed up or excluded', () {
    final constRe = RegExp(r"const\s+_?\w*(?:[Kk]ey|[Pp]refix)\w*\s*=\s*'([a-z0-9_]+)'");
    final prefsRe = RegExp(r"prefs\.(?:get|set)\w*\(\s*'([a-z0-9_]+)'");
    final found = <String, String>{}; // key -> file where it was found

    for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
      if (!file.path.endsWith('.dart')) continue;
      final text = file.readAsStringSync();
      for (final m in constRe.allMatches(text)) {
        found.putIfAbsent(m.group(1)!, () => file.path);
      }
      for (final m in prefsRe.allMatches(text)) {
        found.putIfAbsent(m.group(1)!, () => file.path);
      }
    }
    expect(found.length, greaterThan(10));

    // Matches the regex, but is not a stored preference:
    // customPrefix in own_recipe.dart is the id prefix of own recipes.
    const notPreferences = <String>{'own_p_'};

    for (final entry in found.entries) {
      final key = entry.key;
      if (notPreferences.contains(key)) continue;
      // backupKeyFor also knows the corrupt slots of jsonList/jsonMap keys
      // (e.g. own_recipes_v1_corrupt, from own_recipes_providers.dart).
      final known = excludedKeys.contains(key) || backupKeyFor(key) != null;
      expect(
        known,
        isTrue,
        reason: 'Preference "$key" (found in ${entry.value}) is not in backupKeys or excludedKeys. '
            'Add it to lib/features/backup/domain/backup.dart.',
      );
    }
  });
}
