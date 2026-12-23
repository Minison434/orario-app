import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('FoodPreferences', () {
    test('defaults: healthy, three meals, no snacks, nothing avoided, all equipment', () {
      const p = FoodPreferences.defaults;
      expect(p.goal, DietGoal.healthy);
      expect(p.meals, [MealType.breakfast, MealType.lunch, MealType.dinner]);
      expect(p.allergens, isEmpty);
      expect(p.equipment, allEquipment);
    });

    test('meals follow the number of main meals and snacks', () {
      expect(const FoodPreferences(mainMeals: 2).meals, [MealType.lunch, MealType.dinner]);
      expect(
        const FoodPreferences(mainMeals: 2, snacks: true).meals,
        [MealType.lunch, MealType.dinner, MealType.snack],
      );
      expect(
        const FoodPreferences(snacks: true).meals,
        [MealType.breakfast, MealType.lunch, MealType.dinner, MealType.snack],
      );
    });

    test('goal factors: lose eats less, gain eats more', () {
      expect(DietGoal.lose.kcalFactor, lessThan(1));
      expect(DietGoal.gain.kcalFactor, greaterThan(1));
      expect(DietGoal.maintain.kcalFactor, 1);
      expect(DietGoal.healthy.kcalFactor, 1);
    });

    test('saves and reads back the same value', () {
      const p = FoodPreferences(
        goal: DietGoal.lose,
        mainMeals: 2,
        snacks: true,
        allergens: {Allergen.lactose, Allergen.nuts},
        equipment: {Equipment.oven, Equipment.airfryer},
      );
      expect(FoodPreferences.fromJson(p.toJson()), p);
    });

    test('damaged or missing data gives the defaults', () {
      expect(FoodPreferences.fromJson(null), FoodPreferences.defaults);
      expect(FoodPreferences.fromJson('not json'), FoodPreferences.defaults);
      expect(FoodPreferences.fromJson('[1,2]'), FoodPreferences.defaults);
    });

    test('missing equipment means all of it (nothing hidden); an empty list means none', () {
      expect(FoodPreferences.fromJson('{"goal":"lose"}').equipment, allEquipment);
      expect(FoodPreferences.fromJson('{"equipment":[]}').equipment, isEmpty);
    });

    test('unknown names are dropped, a bad meal count becomes three', () {
      final p = FoodPreferences.fromJson(
        '{"goal":"fly","mainMeals":7,"allergens":["gluten","dust"],"equipment":["oven","laser"]}',
      );
      expect(p.goal, DietGoal.healthy);
      expect(p.mainMeals, 3);
      expect(p.allergens, {Allergen.gluten});
      expect(p.equipment, {Equipment.oven});
    });
  });

  group('foodPreferencesProvider', () {
    test('saves to the device, survives a restart, clear resets', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(foodPreferencesProvider.future), FoodPreferences.defaults);

      const p = FoodPreferences(goal: DietGoal.gain, allergens: {Allergen.eggs});
      await c.read(foodPreferencesProvider.notifier).save(p);
      expect(c.read(foodPreferencesValueProvider), p);

      final restarted = ProviderContainer();
      addTearDown(restarted.dispose);
      expect(await restarted.read(foodPreferencesProvider.future), p);

      await c.read(foodPreferencesProvider.notifier).clear();
      expect(c.read(foodPreferencesValueProvider), FoodPreferences.defaults);
    });
  });
}
