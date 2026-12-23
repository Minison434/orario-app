import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/auto_plan.dart';
import 'package:my_app/features/planner/domain/auto_plan_rules.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

Recipe _dish(
  String id,
  List<RecipeCategory> categories, {
  int minutes = 20,
  Set<MealType> meals = const {},
}) =>
    Recipe(
      id: id,
      title: id,
      servings: 2,
      minutes: minutes,
      ingredients: [RecipeIngredient(ingredientId: 'x', quantity: Quantity.of(1, Unit.pcs))],
      steps: const ['cook'],
      categories: categories,
      meals: meals,
    );

final _monday = DateTime.utc(2026, 10, 19);

bool _yes(Recipe _) => true;

void main() {
  group('autoPlanDishes', () {
    test('breakfast is only a breakfast dish of up to 30 minutes', () {
      final pool = [
        for (var i = 1; i <= 6; i++) _dish('b$i', [RecipeCategory.breakfast]),
        _dish('slow', [RecipeCategory.breakfast], minutes: 45),
        _dish('home', [RecipeCategory.home]),
      ];
      final ids = autoPlanDishes(MealType.breakfast, pool, weekend: false, hasProtein: _yes)
          .map((r) => r.id)
          .toList();
      expect(ids, ['b1', 'b2', 'b3', 'b4', 'b5', 'b6']);
    });

    test('relaxes the time first when there are fewer than five dishes', () {
      // Three quick and three slow breakfasts: the time limit leaves three, dropping it leaves six.
      final pool = [
        for (var i = 1; i <= 3; i++) _dish('q$i', [RecipeCategory.breakfast]),
        for (var i = 1; i <= 3; i++) _dish('s$i', [RecipeCategory.breakfast], minutes: 60),
        _dish('d1', [RecipeCategory.desserts]),
      ];
      final ids = autoPlanDishes(MealType.breakfast, pool, weekend: false, hasProtein: _yes)
          .map((r) => r.id)
          .toList();
      expect(ids.length, 6);
      expect(ids.contains('d1'), isFalse);
    });

    test('relaxes the category last, to suitsMeal without time', () {
      // Two quick breakfasts, two slow ones, two quick desserts and two quick sandwiches.
      final pool = [
        for (var i = 1; i <= 2; i++) _dish('q$i', [RecipeCategory.breakfast]),
        for (var i = 1; i <= 2; i++) _dish('s$i', [RecipeCategory.breakfast], minutes: 60),
        for (var i = 1; i <= 2; i++) _dish('d$i', [RecipeCategory.desserts]),
        for (var i = 1; i <= 2; i++) _dish('w$i', [RecipeCategory.sandwiches]),
      ];
      final ids = autoPlanDishes(MealType.breakfast, pool, weekend: false, hasProtein: _yes)
          .map((r) => r.id)
          .toSet();
      expect(ids, {'q1', 'q2', 's1', 's2', 'd1', 'd2', 'w1', 'w2'});
    });

    test('weekday lunch takes up to 60 minutes, weekend has no limit', () {
      final pool = [
        for (var i = 1; i <= 6; i++) _dish('quick$i', [RecipeCategory.home], minutes: 50),
        for (var i = 1; i <= 6; i++) _dish('long$i', [RecipeCategory.home], minutes: 90),
      ];
      final weekday = autoPlanDishes(MealType.lunch, pool, weekend: false, hasProtein: _yes);
      expect(weekday.every((r) => r.minutes <= 60), isTrue);
      expect(weekday.length, 6);
      final weekend = autoPlanDishes(MealType.lunch, pool, weekend: true, hasProtein: _yes);
      expect(weekend.length, 12);
    });

    test('a snack is never a prep dish', () {
      final pool = [
        for (var i = 1; i <= 5; i++) _dish('snack$i', [RecipeCategory.snacks], minutes: 10),
        _dish('prep', [RecipeCategory.prep, RecipeCategory.snacks], minutes: 10),
      ];
      final ids = autoPlanDishes(MealType.snack, pool, weekend: false, hasProtein: _yes)
          .map((r) => r.id)
          .toList();
      expect(ids, ['snack1', 'snack2', 'snack3', 'snack4', 'snack5']);
    });
  });

  group('second dish and budget in buildAutoPlan', () {
    final kcal = {for (var i = 1; i <= 5; i++) 'm$i': 200, 's1': 300};

    test('a small main gets a second dish that does not repeat it when pairs say no', () {
      // Five small mains, so the lunch is not offered a side dish as a main.
      final mains = [for (var i = 1; i <= 5; i++) _dish('m$i', [RecipeCategory.home])];
      final side = _dish('s1', [RecipeCategory.sides]);
      AutoPlanInput input({required bool Function(Recipe, Recipe) pairs}) => AutoPlanInput(
            days: [_monday],
            meals: const [MealType.lunch],
            recipes: [...mains, side],
            portions: 2,
            dailyKcal: 2400,
            kcalPerServing: (r) => kcal[r.id],
            dishCostPerServing: (_) => const Money.uah(10),
            purchaseCost: (entries) => entries.fold(Money.zero, (s, e) => s + Money.uah(10).times(e.portions)),
            pairs: pairs,
          );

      final withSide = buildAutoPlan(input(pairs: (_, _) => true));
      expect(withSide.entries.length, 2);
      expect(withSide.entries.first.recipeId, startsWith('m'));
      expect(withSide.entries.last.recipeId, 's1');

      final noPairs = buildAutoPlan(input(pairs: (_, _) => false));
      expect(noPairs.entries.length, 1);
      expect(noPairs.entries.single.recipeId, startsWith('m'));
    });

    test('a budget never drops a day below 80% of its calories', () {
      final dishes = {
        'b1': _dish('b1', [RecipeCategory.breakfast]),
        'b2': _dish('b2', [RecipeCategory.breakfast]),
        'x1': _dish('x1', [RecipeCategory.home]),
        'x2': _dish('x2', [RecipeCategory.home]),
      };
      final cost = {'b1': 50, 'b2': 1, 'x1': 100, 'x2': 2};
      final kcalAll = {'b1': 600, 'b2': 300, 'x1': 900, 'x2': 300};
      final result = buildAutoPlan(AutoPlanInput(
        days: [_monday],
        meals: const [MealType.breakfast, MealType.lunch, MealType.dinner],
        recipes: dishes.values.toList(),
        portions: 2,
        dailyKcal: 2400,
        kcalPerServing: (r) => kcalAll[r.id],
        dishCostPerServing: (r) => Money.uah(cost[r.id]!),
        purchaseCost: (entries) =>
            entries.fold(Money.zero, (s, e) => s + Money.uah(cost[e.recipeId]!).times(e.portions)),
        budget: const Money.uah(1),
      ));
      final dayKcal = result.entries.fold<int>(0, (s, e) => s + kcalAll[e.recipeId]! * e.portions);
      expect(result.entries.length, 3);
      expect(dayKcal, greaterThanOrEqualTo((2400 * 0.8).round()));
    });
  });
}
