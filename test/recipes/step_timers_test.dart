import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/features/recipes/domain/step_timers.dart';

void main() {
  List<int> secs(String step) => [for (final t in timersIn(step)) t.seconds];

  group('timersIn', () {
    test('minutes, seconds and hours', () {
      expect(secs('Варіть 5 хвилин.'), [300]);
      expect(secs('Покваште 1 хвилину, поки соус загусне.'), [60]);
      expect(secs('Смажте 30 секунд до аромату.'), [30]);
      expect(secs('Тушкуйте 1 годину.'), [3600]);
      expect(secs('Печіть 2 години.'), [7200]);
      expect(secs('Залишіть на 15 хв.'), [900]);
    });

    test('a range gives its lower end', () {
      expect(secs('Випікайте 7–10 хвилин, поки сир не розтане.'), [420]);
      expect(secs('Готуйте 20-25 хвилин.'), [1200]);
    });

    test('temperatures, volumes and sizes are not times', () {
      expect(secs('Розігрійте духовку до 200 градусів.'), isEmpty);
      expect(secs('Влийте 600 мл води, додайте 3 ст. л. оцту.'), isEmpty);
      expect(secs('Сформуйте кульки діаметром 5 см.'), isEmpty);
      expect(secs('Розподіліть на 4 порції, 2 години не потрібно.'), [7200]);
    });

    test('a short unit must not be the start of a longer word', () {
      expect(secs('Додайте 2 годувальні ложки.'), isEmpty);
      expect(secs('Дайте 3 секундомірні сигнали.'), isEmpty);
    });

    test('several times in one step: in order, no repeats, at most three', () {
      expect(secs('Варіть 10 хвилин, потім 5 хвилин, ще 10 хвилин.'), [600, 300]);
      expect(secs('1 хвилину, 2 хвилини, 3 хвилини, 4 хвилини.'), [60, 120, 180]);
    });

    test('labels', () {
      expect(const StepTimer(30).label, '30 с');
      expect(const StepTimer(300).label, '5 хв');
      expect(const StepTimer(3600).label, '1 год');
      expect(const StepTimer(5400).label, '1 год 30 хв');
    });
  });

  test('real recipes: the steps with a time give sensible timers', () {
    final recipes = parseRecipes(File('assets/seed/recipes.json').readAsStringSync());
    var steps = 0;
    var withTimer = 0;
    for (final r in recipes) {
      for (final s in r.steps) {
        steps++;
        final found = timersIn(s);
        if (found.isNotEmpty) withTimer++;
        for (final t in found) {
          expect(t.seconds, inInclusiveRange(1, 12 * 3600), reason: s);
        }
      }
    }
    // Plenty of steps carry a time, but not all of them.
    expect(withTimer, greaterThan(steps * 0.2));
    expect(withTimer, lessThan(steps * 0.8));
  });

  group('decimals and half hours', () {
    test('a decimal comma or point in minutes', () {
      expect(secs('по 1,5 хвилини з кожного боку'), [90]);
      expect(secs('Варіть 1.5 хвилини.'), [90]);
    });

    test('a decimal in hours', () {
      expect(secs('Тушкуйте 1,5 год.'), [5400]);
    });

    test('a range with decimal hours keeps its lower end', () {
      expect(secs('Запікайте 1,5-2 години.'), [5400]);
    });

    test('half an hour', () {
      expect(secs('Залиште на пів години.'), [1800]);
      expect(secs('Залиште на півгодини.'), [1800]);
    });

    test('half a minute', () {
      expect(secs('Дайте настоятися пів хвилини.'), [30]);
    });

    test('a range of minutes with a hyphen keeps its lower end', () {
      expect(secs('Смажте 1-2 хвилини.'), [60]);
    });
  });
}
