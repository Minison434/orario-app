import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/own_recipes/domain/recipe_text.dart';

const catalog = {
  'flour': 'Борошно',
  'milk': 'Молоко',
  'egg': 'Яйця',
  'onion': 'Цибуля',
  'spring_onion': 'Цибуля зелена',
  'cabbage': 'Капуста білокачанна',
  'sunflower_oil': 'Олія соняшникова',
  'sugar': 'Цукор',
  'salt': 'Сіль',
  'cheese': 'Сир твердий',
  'cottage_cheese': 'Сир кисломолочний',
};

void main() {
  group('matchCatalog', () {
    test('inflected forms match the catalog name', () {
      expect(matchCatalog('борошна', catalog), 'flour');
      expect(matchCatalog('Молока', catalog), 'milk');
      expect(matchCatalog('яйця', catalog), 'egg');
      expect(matchCatalog('цибулі', catalog), 'onion');
      expect(matchCatalog('цукру', catalog), 'sugar');
      expect(matchCatalog('солі', catalog), 'salt');
    });

    test('every word of the catalog name has to be found', () {
      expect(matchCatalog('цибулі', catalog), 'onion'); // not the spring onion
      expect(matchCatalog('зеленої цибулі', catalog), 'spring_onion');
      expect(matchCatalog('сиру кисломолочного', catalog), 'cottage_cheese');
      expect(matchCatalog('олії соняшникової', catalog), 'sunflower_oil');
    });

    test('only the first word of a long catalog name is needed', () {
      expect(matchCatalog('капусти', catalog), 'cabbage');
      expect(matchCatalog('сиру', catalog), 'cheese');
    });

    test('nothing matches an unknown product, short words never match by accident', () {
      expect(matchCatalog('шоколаду', catalog), isNull);
      expect(matchCatalog('', catalog), isNull);
      expect(matchCatalog('со', catalog), isNull);
    });
  });

  group('parseRecipeText', () {
    test('a typical recipe with headers', () {
      const text = '''
Млинці на молоці

Інгредієнти:
- 300 г борошна
- 500 мл молока
- 2 яйця
- 2 ст. л. цукру
- сіль за смаком

Приготування:
1. Змішайте борошно з молоком і яйцями.
2. Смажте по 2 хвилини з кожного боку.
''';
      final r = parseRecipeText(text, catalog);
      expect(r.title, 'Млинці на молоці');
      expect(r.lines.length, 4);
      expect(r.lines[0].ingredientId, 'flour');
      expect(r.lines[0].amount, 300);
      expect(r.lines[0].unit, Unit.g);
      expect(r.lines[1].ingredientId, 'milk');
      expect(r.lines[1].unit, Unit.ml);
      expect(r.lines[2].ingredientId, 'egg');
      expect(r.lines[2].unit, Unit.pcs);
      expect(r.lines[3].ingredientId, 'sugar');
      expect(r.lines[3].unit, Unit.tbsp);
      expect(r.skipped, ['сіль за смаком']);
      expect(r.steps, ['Змішайте борошно з молоком і яйцями.', 'Смажте по 2 хвилини з кожного боку.']);
    });

    test('an unknown product keeps its name and has no catalog id', () {
      final r = parseRecipeText('Інгредієнти\n200 г шоколаду', catalog);
      expect(r.lines.single.name, 'шоколаду');
      expect(r.lines.single.ingredientId, isNull);
    });

    test('no headers: the first short line is the title, ingredient lines are recognised, long text is the steps', () {
      const text = '''
Сирники
200 г сиру кисломолочного
1 яйце
2 ст. л. цукру
Змішайте всі інгредієнти до однорідності, сформуйте невеликі сирники й обсмажте з двох боків.
''';
      final r = parseRecipeText(text, catalog);
      expect(r.title, 'Сирники');
      expect(r.lines.map((l) => l.ingredientId), ['cottage_cheese', 'egg', 'sugar']);
      expect(r.steps.length, 1);
      expect(r.steps.single, startsWith('Змішайте'));
    });

    test('steps are split by line and list markers are removed', () {
      final r = parseRecipeText('Приготування:\n- Нарізати цибулю.\n• Обсмажити.\n3) Додати сіль.', catalog);
      expect(r.steps, ['Нарізати цибулю.', 'Обсмажити.', 'Додати сіль.']);
    });

    test('a numbered long line in the ingredient section starts the steps', () {
      const text = 'Інгредієнти:\n200 г борошна\n1. Змішайте борошно з водою й вимісіть тісто.';
      final r = parseRecipeText(text, catalog);
      expect(r.lines.length, 1);
      expect(r.steps, ['Змішайте борошно з водою й вимісіть тісто.']);
    });

    test('empty and unreadable text gives an empty result and never throws', () {
      expect(parseRecipeText('', catalog).isEmpty, isTrue);
      expect(parseRecipeText('   \n\n  ', catalog).isEmpty, isTrue);
      expect(parseRecipeText('Інгредієнти:', catalog).isEmpty, isTrue);
      expect(() => parseRecipeText('\u0000\u0001 ½ / /', catalog), returnsNormally);
    });

    test('the limits of an own recipe are respected', () {
      final many = List.generate(60, (i) => '${i + 1} г борошна').join('\n');
      final steps = List.generate(50, (i) => 'Крок ${i + 1}: ${'а' * 700}').join('\n');
      final r = parseRecipeText('Інгредієнти:\n$many\nПриготування:\n$steps', catalog);
      expect(r.lines.length, maxLines);
      expect(r.steps.length, maxSteps);
      expect(r.steps.first.length, maxStepLength);
    });

    test('windows line endings work', () {
      final r = parseRecipeText('Борщ\r\nІнгредієнти:\r\n300 г капусти\r\n', catalog);
      expect(r.title, 'Борщ');
      expect(r.lines.single.ingredientId, 'cabbage');
    });
  });

  group('water', () {
    test('isWater: water and its qualifiers, but not coconut water or a water-washed cucumber', () {
      expect(isWater('Вода'), isTrue);
      expect(isWater('Холодна вода'), isTrue);
      expect(isWater("Кип'яток"), isTrue);
      expect(isWater('кип’яток'), isTrue);
      expect(isWater('Кокосова вода'), isFalse);
      expect(isWater('вода з-під огірків'), isFalse);
      expect(isWater('Борошно'), isFalse);
    });

    test('a water line is not a line; its amount goes to the first step', () {
      final r = parseRecipeText('Інгредієнти:\n200 г борошна\nВода 500 мл\nПриготування:\nЗмішайте.', catalog);
      expect(r.lines.length, 1);
      expect(r.lines.single.ingredientId, 'flour');
      expect(r.steps, ['Вода: 500 мл.', 'Змішайте.']);
    });

    test('two water lines are one step; a recipe with only water is not empty', () {
      final r = parseRecipeText('Інгредієнти:\nВода 1 л\nХолодна вода 200 мл', catalog);
      expect(r.lines, isEmpty);
      expect(r.steps, ['Вода: 1000 мл, 200 мл.']);
      expect(r.isEmpty, isFalse);
    });

    test('water in the steps section is text, not an amount', () {
      final r = parseRecipeText('Приготування:\nДоліть водою до 2 л.', catalog);
      expect(r.steps, ['Доліть водою до 2 л.']);
    });

    test('a full steps list sends the water step to skipped', () {
      final skipped = <String>[];
      final steps = List.generate(maxSteps, (i) => 'Крок ${i + 1}.');
      expect(withWaterStep(steps, ['2000 мл'], skipped), steps);
      expect(skipped, ['Вода: 2000 мл.']);
    });

    test('no amounts gives the steps as they are', () {
      final skipped = <String>[];
      expect(withWaterStep(['Крок.'], const [], skipped), ['Крок.']);
      expect(skipped, isEmpty);
    });

    test('amounts are written with the Ukrainian units and a decimal comma', () {
      expect(waterAmountText(2000, 'ml'), '2000 мл');
      expect(waterAmountText(1, 'tbsp'), '1 ст. л.');
      expect(waterAmountText(1.5, 'pcs'), '1,5 шт');
      expect(waterAmountText(5, 'tsp'), '5 ч. л.');
      expect(waterAmountText(200, 'g'), '200 г');
    });
  });
}
