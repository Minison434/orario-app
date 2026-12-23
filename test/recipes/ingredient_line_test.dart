import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/domain/ingredient_line.dart';

void main() {
  ParsedLine? p(String s) => parseIngredientLine(s);

  void expectLine(String source, String name, double amount, String unit) {
    final r = p(source);
    expect(r, isNotNull, reason: source);
    expect(r!.name, name, reason: source);
    expect(r.amount, closeTo(amount, 0.001), reason: source);
    expect(r.unit, unit, reason: source);
  }

  group('amount before the name', () {
    test('grams and kilograms (kilograms become grams)', () {
      expectLine('200 г борошна', 'борошна', 200, 'g');
      expectLine('200г борошна', 'борошна', 200, 'g');
      expectLine('1 кг картоплі', 'картоплі', 1000, 'g');
      expectLine('0,5 кг м\'яса', 'м\'яса', 500, 'g');
      expectLine('300 грамів сиру', 'сиру', 300, 'g');
      expectLine('2.5 кг моркви', 'моркви', 2500, 'g');
    });

    test('millilitres and litres (litres become millilitres)', () {
      expectLine('250 мл молока', 'молока', 250, 'ml');
      expectLine('1 л води', 'води', 1000, 'ml');
      expectLine('0,5 л кефіру', 'кефіру', 500, 'ml');
      expectLine('2 літри бульйону', 'бульйону', 2000, 'ml');
    });

    test('spoons', () {
      expectLine('2 ст. л. олії', 'олії', 2, 'tbsp');
      expectLine('2 ст.л. олії', 'олії', 2, 'tbsp');
      expectLine('3 столові ложки цукру', 'цукру', 3, 'tbsp');
      expectLine('1 ч. л. солі', 'солі', 1, 'tsp');
      expectLine('1 чайна ложка соди', 'соди', 1, 'tsp');
      expectLine('1/2 ч. л. перцю', 'перцю', 0.5, 'tsp');
    });

    test('pieces', () {
      expectLine('3 яйця', 'яйця', 3, 'pcs');
      expectLine('2 шт цибулі', 'цибулі', 2, 'pcs');
      expectLine('2 штуки моркви', 'моркви', 2, 'pcs');
      expectLine('1 цибулина', 'цибулина', 1, 'pcs');
    });

    test('fractions and mixed numbers', () {
      expectLine('1/2 лимона', 'лимона', 0.5, 'pcs');
      expectLine('1 1/2 склянки молока', 'молока', 375, 'ml');
      expectLine('½ ч. л. кориці', 'кориці', 0.5, 'tsp');
    });

    test('a glass is 250 ml', () {
      expectLine('1 склянка молока', 'молока', 250, 'ml');
      expectLine('2 склянки води', 'води', 500, 'ml');
    });
  });

  group('amount after the name', () {
    test('name, then amount', () {
      expectLine('Борошно - 200 г', 'Борошно', 200, 'g');
      expectLine('Молоко: 250 мл', 'Молоко', 250, 'ml');
      expectLine('Цукор 2 ст. л.', 'Цукор', 2, 'tbsp');
      expectLine('Яйця — 3 шт', 'Яйця', 3, 'pcs');
    });
  });

  group('lines with decoration', () {
    test('list markers and spaces are dropped', () {
      expectLine('- 200 г борошна', 'борошна', 200, 'g');
      expectLine('• 200 г борошна', 'борошна', 200, 'g');
      expectLine('* 200 г борошна', 'борошна', 200, 'g');
      expectLine('1. 200 г борошна', 'борошна', 200, 'g');
      expectLine('  200   г   борошна  ', 'борошна', 200, 'g');
    });

    test('a note in brackets or after a comma is dropped from the name', () {
      expectLine('200 г борошна (просіяного)', 'борошна', 200, 'g');
      expectLine('2 яйця, великих', 'яйця', 2, 'pcs');
    });
  });

  group('lines that are not ingredients', () {
    test('empty and no number', () {
      expect(p(''), isNull);
      expect(p('   '), isNull);
      expect(p('сіль за смаком'), isNull);
      expect(p('Інгредієнти:'), isNull);
    });

    test('a numbered step is not an ingredient', () {
      expect(p('2. Смажте по 2 хвилини з кожного боку.'), isNull);
      expect(p('3) Додайте сіль'), isNull);
    });

    test('no name', () {
      expect(p('200 г'), isNull);
      expect(p('3'), isNull);
    });

    test('nonsense amounts are refused', () {
      expect(p('0 г борошна'), isNull);
      expect(p('-5 г борошна'), isNull);
      expect(p('99999999 г борошна'), isNull);
    });

    test('a very long name is refused', () {
      expect(p('200 г ${'а' * 200}'), isNull);
    });
  });

  group('ranges take the upper end', () {
    test('a range before the name', () {
      expectLine('200-300 г борошна', 'борошна', 300, 'g');
      expectLine('2-3 яйця', 'яйця', 3, 'pcs');
      expectLine('200 – 300 мл води', 'води', 300, 'ml');
      expectLine('1-1,5 кг картоплі', 'картоплі', 1500, 'g');
    });

    test('a range after the name', () {
      expectLine('Борошно - 200-300 г', 'Борошно', 300, 'g');
    });
  });

  group('percent, decimal comma and cans', () {
    test('a percentage is part of the name, not an amount', () {
      expectLine('Сметана 20% 100 г', 'Сметана 20%', 100, 'g');
    });

    test('a decimal comma stays in the name', () {
      expectLine('Молоко 2,5% 200 мл', 'Молоко 2,5%', 200, 'ml');
    });

    test('a can is one piece', () {
      expectLine('Тунец консервированный 1 бан.', 'Тунец консервированный', 160, 'g');
      expectLine('1 банка кукурудзи', 'кукурудзи', 340, 'g');
      expectLine('2 б. горошку', 'горошку консервованого', 800, 'g');
      expectLine('1 банка пива', 'пива', 1, 'pcs');
    });

    test('a word that starts like a can is not a unit', () {
      expectLine('1 банан', 'банан', 1, 'pcs');
    });

    test('a count of portions is still not an ingredient', () {
      expectLine('Соль 2 щепот.', 'Соль', 2, 'g');
    });
  });

  group('measure words', () {
    test('cloves, heads, bunches, cans, packs, pinches, slices, stalks', () {
      expectLine('2 зубчики часнику', 'часнику', 10, 'g');
      expectLine('Часник 3 зубчики', 'Часник', 15, 'g');
      expectLine('1 головка часнику', 'часнику', 40, 'g');
      expectLine('1 головка капусти', 'головка капусти', 1, 'pcs');
      expectLine('1 пучок кропу', 'кропу', 40, 'g');
      expectLine('1 пучок шпинату', 'пучок шпинату', 1, 'pcs');
      expectLine('2 банки горошку', 'горошку консервованого', 800, 'g');
      expectLine('1 банка (240 г) квасолі', 'квасолі', 240, 'g');
      expectLine('1 банка пива', 'пива', 1, 'pcs');
      expectLine('1 пачка масла', 'масла', 200, 'g');
      expectLine('Сир кисломолочний 1 пачка', 'Сир кисломолочний', 350, 'g');
      expectLine('Соль 2 щепот.', 'Соль', 2, 'g');
      expectLine('2 скибки хліба', 'хліба', 60, 'g');
      expectLine('3 стебла селери', 'селери', 120, 'g');
    });
  });
}
