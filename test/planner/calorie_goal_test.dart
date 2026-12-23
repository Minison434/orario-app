import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/storage/safe_prefs.dart';
import 'package:my_app/features/nutrition/data/nutrition_providers.dart';
import 'package:my_app/features/nutrition/presentation/goal_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

class _ReadOnlyStore extends InMemorySharedPreferencesStore {
  _ReadOnlyStore() : super.empty();

  @override
  Future<bool> setValue(String valueType, String key, Object value) async => false;
}

ProviderContainer container() {
  final c = ProviderContainer();
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('calorie goal storage', () {
    test('defaults to 2000 and can be changed and restored', () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      expect(await c.read(calorieGoalProvider.future), 2000);

      await c.read(calorieGoalProvider.notifier).set(1800);
      expect(c.read(calorieGoalProvider).value, 1800);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('kcal_goal_v1'), 1800);

      final again = container();
      expect(await again.read(calorieGoalProvider.future), 1800);
    });

    test('a bad saved value falls back to the default', () async {
      SharedPreferences.setMockInitialValues({'kcal_goal_v1': 50});
      expect(await container().read(calorieGoalProvider.future), 2000);
      SharedPreferences.setMockInitialValues({'kcal_goal_v1': 99999});
      expect(await container().read(calorieGoalProvider.future), 2000);
    });

    test('values outside 800-6000 are rejected', () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      await c.read(calorieGoalProvider.future);
      final n = c.read(calorieGoalProvider.notifier);
      expect(() => n.set(799), throwsRangeError);
      expect(() => n.set(6001), throwsRangeError);
      await n.set(800);
      await n.set(6000);
      expect(c.read(calorieGoalProvider).value, 6000);
    });
  });

  test('a refused write keeps the old goal', () async {
    SharedPreferences.setMockInitialValues({});
    SharedPreferencesStorePlatform.instance = _ReadOnlyStore();
    final c = container();
    await c.read(calorieGoalProvider.future);

    await expectLater(
      c.read(calorieGoalProvider.notifier).set(1800),
      throwsA(isA<StorageWriteException>()),
    );
    expect(c.read(calorieGoalProvider).value, 2000);
  });

  group('parseCalorieGoal', () {
    test('accepts numbers in range, with spaces', () {
      expect(parseCalorieGoal('2000'), 2000);
      expect(parseCalorieGoal(' 2 500 '), 2500);
      expect(parseCalorieGoal('800'), 800);
      expect(parseCalorieGoal('6000'), 6000);
    });

    test('rejects empty, small, large, negative, decimals and text', () {
      for (final bad in ['', '  ', '799', '6001', '-2000', '2000.5', '2000,5', 'abc', '20', '12345']) {
        expect(parseCalorieGoal(bad), isNull, reason: bad);
      }
    });
  });
}
