import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/presentation/auto_plan_swap.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

Recipe _dish(String id, RecipeCategory category) => Recipe(
      id: id,
      title: id,
      servings: 2,
      minutes: 20,
      ingredients: const [],
      steps: const ['cook'],
      categories: [category],
    );

final _b1 = _dish('b1', RecipeCategory.breakfast);
final _b2 = _dish('b2', RecipeCategory.breakfast);
final _b3 = _dish('b3', RecipeCategory.breakfast);
final _m1 = _dish('m1', RecipeCategory.home);
final _m2 = _dish('m2', RecipeCategory.home);
final _plain = _dish('m3', RecipeCategory.home);
final _s1 = _dish('s1', RecipeCategory.sides);
final _s2 = _dish('s2', RecipeCategory.sides);
final _cake = _dish('d1', RecipeCategory.desserts);

// Not in the order of ids on purpose.
final _pool = [_s2, _m2, _b3, _cake, _b1, _plain, _m1, _s1, _b2];

Recipe? _next(
  Recipe current,
  MealType meal, {
  List<Recipe>? pool,
  Set<String> avoid = const {},
  bool Function(Recipe)? fits,
  bool Function(Recipe)? protein,
  Set<String> forbidden = const {},
}) =>
    nextSwapDish(
      current: current,
      meal: meal,
      pool: pool ?? _pool,
      hasProtein: protein ?? (r) => r.id == 'm1' || r.id == 'm2',
      avoidIds: avoid,
      forbiddenIds: forbidden,
      fitsBudget: fits ?? (_) => true,
    );

void main() {
  test('goes round the dishes of the meal by id', () {
    // Breakfast takes breakfasts and desserts: b1, b2, b3, d1.
    expect(_next(_b1, MealType.breakfast)?.id, 'b2');
    expect(_next(_b3, MealType.breakfast)?.id, 'd1');
    expect(_next(_cake, MealType.breakfast)?.id, 'b1');
  });

  test('lunch and dinner get a main dish with protein', () {
    for (final meal in [MealType.lunch, MealType.dinner]) {
      expect(_next(_m1, meal)?.id, 'm2');
      // Not the dish without protein, a side or a dessert.
      expect(_next(_m2, meal)?.id, 'm1');
    }
  });

  test('without protein any main will do, without mains any suiting dish', () {
    expect(_next(_m2, MealType.lunch, protein: (_) => false)?.id, 'm3');
    expect(_next(_b1, MealType.lunch, pool: [_s1, _s2])?.id, 's1');
  });

  test('a side dish gives way to a side dish', () {
    expect(_next(_s1, MealType.lunch)?.id, 's2');
    expect(_next(_s2, MealType.dinner)?.id, 's1');
  });

  test('avoided dishes are skipped, and allowed again when nothing else is left', () {
    expect(_next(_b1, MealType.breakfast, avoid: {'b2'})?.id, 'b3');
    expect(_next(_b1, MealType.breakfast, avoid: {'b2', 'b3', 'd1'})?.id, 'b2');
  });

  test('a dish of the same day and meal is never offered', () {
    expect(_next(_b1, MealType.breakfast, forbidden: {'b2'})?.id, 'b3');
    // Not even when only avoided dishes are left.
    expect(
      _next(_b1, MealType.breakfast, avoid: {'b3', 'd1'}, forbidden: {'b2'})?.id,
      'b3',
    );
    expect(_next(_b1, MealType.breakfast, forbidden: {'b2', 'b3', 'd1'}), isNull);
  });

  test('the budget holds in both passes', () {
    expect(_next(_b1, MealType.breakfast, fits: (r) => r.id == 'd1')?.id, 'd1');
    expect(
      _next(_b1, MealType.breakfast, avoid: {'b3'}, fits: (r) => r.id == 'b3')?.id,
      'b3',
    );
  });

  test('null when nothing else fits', () {
    expect(_next(_b1, MealType.breakfast, fits: (_) => false), isNull);
    expect(_next(_b1, MealType.breakfast, pool: [_b1]), isNull);
    expect(_next(_b1, MealType.breakfast, pool: []), isNull);
  });
}
