import 'dart:convert';

import '../../planner/domain/meal_plan.dart';
import 'food_tags.dart';

export 'food_tags.dart';

/// What the person wants from their food. A general target, not medical advice.
enum DietGoal {
  healthy(1.0),
  maintain(1.0),
  lose(0.85),
  gain(1.15);

  const DietGoal(this.kcalFactor);

  /// Multiplier of the daily calorie goal used when planning.
  final double kcalFactor;
}

/// Personal food settings: goal, meals per day, avoided foods and equipment.
/// Budget and the calorie goal live in their own features.
class FoodPreferences {
  const FoodPreferences({
    this.goal = DietGoal.healthy,
    this.mainMeals = 3,
    this.snacks = false,
    this.allergens = const {},
    this.equipment = allEquipment,
  }) : assert(mainMeals == 2 || mainMeals == 3);

  final DietGoal goal;

  /// Main meals per day: 2 (lunch and dinner) or 3 (with breakfast).
  final int mainMeals;
  final bool snacks;
  final Set<Allergen> allergens;
  /// What the kitchen has besides a stove. All of it until the person unticks something,
  /// so a fresh install hides no dish.
  final Set<Equipment> equipment;

  static const defaults = FoodPreferences();

  /// The meals of a day, in order.
  List<MealType> get meals => [
        if (mainMeals == 3) MealType.breakfast,
        MealType.lunch,
        MealType.dinner,
        if (snacks) MealType.snack,
      ];

  FoodPreferences copyWith({
    DietGoal? goal,
    int? mainMeals,
    bool? snacks,
    Set<Allergen>? allergens,
    Set<Equipment>? equipment,
  }) =>
      FoodPreferences(
        goal: goal ?? this.goal,
        mainMeals: mainMeals ?? this.mainMeals,
        snacks: snacks ?? this.snacks,
        allergens: allergens ?? this.allergens,
        equipment: equipment ?? this.equipment,
      );

  String toJson() => jsonEncode({
        'goal': goal.name,
        'mainMeals': mainMeals,
        'snacks': snacks,
        'allergens': [for (final a in allergens) a.name],
        'equipment': [for (final e in equipment) e.name],
      });

  /// Reads saved settings; anything unreadable falls back to the defaults for
  /// that field, so a damaged file never blocks the app.
  factory FoodPreferences.fromJson(String? source) {
    if (source == null) return defaults;
    try {
      final m = jsonDecode(source);
      if (m is! Map<String, dynamic>) return defaults;
      final meals = m['mainMeals'];
      return FoodPreferences(
        goal: DietGoal.values.asNameMap()[m['goal']] ?? DietGoal.healthy,
        mainMeals: meals == 2 ? 2 : 3,
        snacks: m['snacks'] == true,
        allergens: _enums(Allergen.values, m['allergens']),
        equipment: m.containsKey('equipment') ? _enums(Equipment.values, m['equipment']) : allEquipment,
      );
    } on FormatException {
      return defaults;
    }
  }

  @override
  bool operator ==(Object other) =>
      other is FoodPreferences &&
      other.goal == goal &&
      other.mainMeals == mainMeals &&
      other.snacks == snacks &&
      other.allergens.length == allergens.length &&
      other.allergens.containsAll(allergens) &&
      other.equipment.length == equipment.length &&
      other.equipment.containsAll(equipment);

  @override
  int get hashCode => Object.hash(goal, mainMeals, snacks, Object.hashAllUnordered(allergens), Object.hashAllUnordered(equipment));
}

Set<T> _enums<T extends Enum>(List<T> values, Object? raw) {
  if (raw is! List) return {};
  final byName = {for (final v in values) v.name: v};
  return {
    for (final name in raw)
      if (byName[name] != null) byName[name]!,
  };
}
