import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/domain/ingredient_line.dart';

void main() {
  for (final (s, n) in [('1. Томати 300 г', 'Томати'), ('2. Томатна паста 2 ст. л.', 'Томатна паста'), ("3. М'яти 10 г", "М'яти"), ('4. Капусти 1 кг', 'Капусти'), ('5) Сметана 20% 100 г', 'Сметана 20%')]) {
    test('product: $s', () => expect(parseIngredientLine(s)?.name, n));
  }
  for (final s in [
    '1. Змішати 200 г борошна', '2. Всипати цукор 100 г', '3. Варити 10 хв', '1. Влити молоко 500 мл',
    '2. Нарізати цибулю 2 шт', '1. Взяти 3 яйця', '2. Покласти масло 50 г', '1. Тісто: змішати 300 г борошна',
    '1. Спочатку додайте олію 2 ст. л.', '2. Потім всипте цукор 100 г',
  ]) {
    test('step: $s', () => expect(parseIngredientLine(s)?.name, isNull));
  }
}
