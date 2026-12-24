import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/recipe_text.dart';

void main() {
  test('numbered products with the name first are read, the steps stay steps', () {
    final r = parseRecipeText(
      'Млинці\n1. Борошно 300 г\n2. Молоко 500 мл\n3. Цукор 2 ст. л.\n4. Яйця 3 шт\n1. Змішати все.\n2. Смажити 2 хвилини з кожного боку.',
      const {},
    );
    expect([for (final l in r.lines) (l.name, l.amount, l.unit)], [
      ('Борошно', 300.0, Unit.g), ('Молоко', 500.0, Unit.ml), ('Цукор', 2.0, Unit.tbsp), ('Яйця', 3.0, Unit.pcs),
    ]);
    expect(r.steps, ['Змішати все.', 'Смажити 2 хвилини з кожного боку.']);
    expect(r.skipped, isEmpty);
  });

  test('"2)" and a dash work too, a product without an amount is reported', () {
    final r = parseRecipeText('Салат\nІнгредієнти:\n1) Сир - 200 г\n2) Сметана 20% 100 г\n3) Сіль', const {});
    expect([for (final l in r.lines) (l.name, l.amount)], [('Сир', 200.0), ('Сметана 20%', 100.0)]);
    expect(r.skipped, ['Сіль']);
  });

  for (final step in ['Додати олію 2 ст. л.', 'Всипте цукор 100 г', 'Варити 10 хв', 'Влити молоко 500 мл', 'Запікати 40', 'Нарізати цибулю 1 шт']) {
    test('a numbered step is never a product: $step', () {
      final r = parseRecipeText('Страва\n300 г борошна\n1. $step\n2. Подавати.', const {});
      expect(r.lines, hasLength(1));
      expect(r.steps, [step, 'Подавати.']);
    });
  }
}
