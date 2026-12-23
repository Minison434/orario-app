import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/shopping/presentation/quick_add.dart';

const _catalog = {'milk': 'Молоко', 'bread': 'Хліб', 'egg': 'Яйця'};

List<String> titles(String input) => [for (final p in parseQuickAdd(input, catalog: _catalog)) p.title];

void main() {
  test('commas split; an amount is put after the catalog name', () {
    expect(titles('молоко, хліб, 10 яєць'), ['молоко', 'хліб', 'Яйця — 10 шт']);
  });

  test('new lines and semicolons split, empty pieces are dropped', () {
    expect(titles('молоко\nхліб; ;сіль,\n'), ['молоко', 'хліб', 'сіль']);
  });

  test('a decimal comma does not split', () {
    expect(titles('молоко 2,5%'), ['молоко 2,5%']);
    expect(titles('2,5% молоко'), ['2,5% молоко']);
  });

  test('unknown words stay as typed', () {
    expect(titles('зубна паста, Корм для кота'), ['зубна паста', 'Корм для кота']);
  });

  test('nothing typed gets lost', () {
    for (final text in [
      'сир (твердий) 200 г',
      '2-3 банани',
      '1/3 лимона',
      '7UP',
      'Омега-3',
      'кава 3 в 1',
      '2 банки кукурудзи',
    ]) {
      expect(titles(text), [text], reason: text);
    }
  });

  test('a title too long for the list keeps the typed text', () {
    final long = '2 ${'а' * 58}';
    final piece = parseQuickAdd(long).single;
    expect(piece.title, long);
    expect(piece.raw, long);
  });
}
