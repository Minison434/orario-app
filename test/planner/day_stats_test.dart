import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/domain/day_stats.dart';

void main() {
  const minutes = {'soup': 60, 'salad': 15, 'cutlets': 35};
  const kcal = {'soup': 300, 'salad': 120, 'cutlets': 450};

  DayStats stats(List<DayDish> dishes) => dayStats(dishes, minutes: minutes, kcalPerServing: kcal);

  test('an empty day has nothing', () {
    final s = stats(const []);
    expect(s.dishes, 0);
    expect(s.cookMinutes, 0);
    expect(s.kcal, 0);
  });

  test('one dish: its time, and calories times portions', () {
    final s = stats(const [DayDish(recipeId: 'soup', portions: 2)]);
    expect(s.dishes, 1);
    expect(s.cookMinutes, 60);
    expect(s.kcal, 600);
  });

  test('several dishes add up', () {
    final s = stats(const [
      DayDish(recipeId: 'soup', portions: 4),
      DayDish(recipeId: 'salad', portions: 1),
      DayDish(recipeId: 'cutlets', portions: 3),
    ]);
    expect(s.dishes, 3);
    expect(s.cookMinutes, 60 + 15 + 35);
    expect(s.kcal, 300 * 4 + 120 + 450 * 3);
  });

  test('the same dish twice in a day is cooked once but eaten twice', () {
    final s = stats(const [
      DayDish(recipeId: 'soup', portions: 2),
      DayDish(recipeId: 'soup', portions: 3),
    ]);
    expect(s.dishes, 2);
    expect(s.cookMinutes, 60);
    expect(s.kcal, 300 * 5);
  });

  test('a dish without known time or calories counts for zero, not for an error', () {
    final s = stats(const [
      DayDish(recipeId: 'mystery', portions: 2),
      DayDish(recipeId: 'salad', portions: 1),
    ]);
    expect(s.dishes, 2);
    expect(s.cookMinutes, 15);
    expect(s.kcal, 120);
  });

  test('a time or calorie value that is not positive counts for zero', () {
    final s = dayStats(
      const [DayDish(recipeId: 'a', portions: 2), DayDish(recipeId: 'b', portions: 2)],
      minutes: const {'a': -5, 'b': 10},
      kcalPerServing: const {'a': -100, 'b': 50},
    );
    expect(s.cookMinutes, 10);
    expect(s.kcal, 100);
  });

  test('the input list is not changed', () {
    final dishes = [const DayDish(recipeId: 'soup', portions: 1), const DayDish(recipeId: 'soup', portions: 1)];
    stats(dishes);
    expect(dishes.length, 2);
  });
}
