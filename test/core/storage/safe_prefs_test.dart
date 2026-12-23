import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/storage/safe_prefs.dart';
import 'package:my_app/features/planner/data/local_plan_store.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/shopping/data/local_checked_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'probe_v1';

bool _anyIs(SharedPreferences prefs, Object raw) =>
    prefs.getKeys().any((k) => prefs.get(k) == raw);

bool _intactNever(String raw) => false;
bool _intactAlways(String raw) => true;

String _ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

void main() {
  group('keepDamaged / readSafe / writeSafe', () {
    test('the same damaged raw is copied only once', () async {
      SharedPreferences.setMockInitialValues({_key: '{bad'});
      final prefs = await SharedPreferences.getInstance();

      await keepDamaged(prefs, _key, _intactNever);
      await keepDamaged(prefs, _key, _intactNever);

      final copies = prefs.getKeys().where((k) => prefs.get(k) == '{bad');
      expect(copies.length, 2, reason: 'main key + one slot, got $copies');
      expect(prefs.getString('${_key}_corrupt'), '{bad');
    });

    test('two different damaged values are both kept', () async {
      SharedPreferences.setMockInitialValues({_key: '{one'});
      final prefs = await SharedPreferences.getInstance();

      await keepDamaged(prefs, _key, _intactNever);
      await prefs.setString(_key, '{two');
      await keepDamaged(prefs, _key, _intactNever);

      expect(_anyIs(prefs, '{one'), isTrue);
      expect(_anyIs(prefs, '{two'), isTrue);
    });

    test('an intact value makes no copy', () async {
      SharedPreferences.setMockInitialValues({_key: '[1]'});
      final prefs = await SharedPreferences.getInstance();

      await keepDamaged(prefs, _key, _intactAlways);

      expect(prefs.getKeys(), {_key});
    });

    test('a later writeSafe does not remove the copy', () async {
      SharedPreferences.setMockInitialValues({_key: '{bad'});
      final prefs = await SharedPreferences.getInstance();

      await writeSafe(prefs, _key, 'fresh', intact: _intactNever);

      expect(prefs.getString(_key), 'fresh');
      expect(_anyIs(prefs, '{bad'), isTrue);
    });

    test('readSafe returns the raw value and keeps it', () async {
      SharedPreferences.setMockInitialValues({_key: '{bad'});
      final prefs = await SharedPreferences.getInstance();

      expect(await readSafe(prefs, _key, _intactNever), '{bad');
      expect(_anyIs(prefs, '{bad'), isTrue);
    });

    test('writeSafe with null removes the key', () async {
      SharedPreferences.setMockInitialValues({_key: 'x'});
      final prefs = await SharedPreferences.getInstance();

      await writeSafe(prefs, _key, null);

      expect(prefs.containsKey(_key), isFalse);
    });
  });

  group('LocalPlanStore archive (D4)', () {
    final clockDay = DateTime.utc(2026, 12, 22);
    DateTime clock() => clockDay;

    test('plan entry exactly 400 days old stays in the main key', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final entry = PlanEntry(
        date: clockDay.subtract(const Duration(days: 400)),
        meal: MealType.lunch,
        recipeId: 'edge',
        portions: 2,
      );

      await LocalPlanStore(clock: clock).save([entry]);

      expect(decodePlan(prefs.getString('meal_plan_v1')).map((e) => e.id).toList(), [entry.id]);
      expect(prefs.containsKey('meal_plan_archive_v1'), isFalse);
    });

    test('plan entry 401 days old goes to meal_plan_archive_v1', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final old = PlanEntry(
        date: clockDay.subtract(const Duration(days: 401)),
        meal: MealType.lunch,
        recipeId: 'old',
        portions: 2,
      );
      final today = PlanEntry(date: clockDay, meal: MealType.dinner, recipeId: 'today', portions: 2);

      await LocalPlanStore(clock: clock).save([old, today]);

      expect(decodePlan(prefs.getString('meal_plan_v1')).map((e) => e.id).toList(), [today.id]);
      expect(decodePlan(prefs.getString('meal_plan_archive_v1')).map((e) => e.id).toList(), [old.id]);
    });
  });

  group('LocalCheckedStore marks (D4)', () {
    final clockDay = DateTime.utc(2026, 12, 22);
    DateTime clock() => clockDay;

    test('mark whose period ended exactly 60 days ago stays', () async {
      final endDay = clockDay.subtract(const Duration(days: 60));
      final edge = '${_ymd(endDay.subtract(const Duration(days: 6)))}-${_ymd(endDay)}|flour|g';
      SharedPreferences.setMockInitialValues({'shopping_checked_v1': [edge]});
      final prefs = await SharedPreferences.getInstance();

      await LocalCheckedStore(clock: clock).setChecked('20261222-20261228|milk|ml', true);

      expect(prefs.getStringList('shopping_checked_v1'), contains(edge));
    });

    test('mark whose period ended 61 days ago is dropped', () async {
      final endDay = clockDay.subtract(const Duration(days: 61));
      final old = '${_ymd(endDay.subtract(const Duration(days: 6)))}-${_ymd(endDay)}|flour|g';
      SharedPreferences.setMockInitialValues({'shopping_checked_v1': [old]});
      final prefs = await SharedPreferences.getInstance();

      await LocalCheckedStore(clock: clock).setChecked('20261222-20261228|milk|ml', true);

      expect(prefs.getStringList('shopping_checked_v1'), isNot(contains(old)));
    });
  });
}
