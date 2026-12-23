import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/shopping/data/extra_items_provider.dart';
import 'package:my_app/features/shopping/domain/extra_items.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('cleanExtraTitle', () {
    test('trims, collapses spaces and drops control characters', () {
      expect(cleanExtraTitle('  Хліб   білий \n'), 'Хліб білий');
      expect(cleanExtraTitle('Мило\u0000\u0007'), 'Мило');
    });

    test('empty, blank and too long names are refused', () {
      expect(cleanExtraTitle(''), isNull);
      expect(cleanExtraTitle('   \n\t'), isNull);
      expect(cleanExtraTitle('а' * (maxExtraTitle + 1)), isNull);
      expect(cleanExtraTitle('а' * maxExtraTitle), isNotNull);
    });
  });

  group('parseExtras', () {
    test('round trip', () {
      const items = [ExtraItem(id: 'a', title: 'Хліб'), ExtraItem(id: 'b', title: 'Мило', checked: true)];
      final back = parseExtras(encodeExtras(items));
      expect([for (final i in back) (i.id, i.title, i.checked)], [('a', 'Хліб', false), ('b', 'Мило', true)]);
    });

    test('damaged data gives an empty list, bad entries are skipped', () {
      expect(parseExtras(null), isEmpty);
      expect(parseExtras('not json'), isEmpty);
      expect(parseExtras('{"a":1}'), isEmpty);
      final items = parseExtras(
        '[{"id":"a","title":"Хліб"},{"id":"a","title":"Дубль"},{"id":"","title":"x"},{"id":"c","title":"  "},5,{"id":"d","title":"Сир","checked":true}]',
      );
      expect([for (final i in items) i.id], ['a', 'd']);
    });

    test('never more than the maximum', () {
      final many = encodeExtras([for (var i = 0; i < 150; i++) ExtraItem(id: 'i$i', title: 'Товар $i')]);
      expect(parseExtras(many).length, maxExtraItems);
    });
  });

  group('extraItemsProvider', () {
    test('add, tick, remove and clear bought are saved on the device', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(extraItemsProvider.future);
      final n = c.read(extraItemsProvider.notifier);

      expect(await n.add('  Хліб '), isTrue);
      expect(await n.add('   '), isFalse);
      expect(await n.add('Молоко'), isTrue);
      var items = c.read(extraItemsValueProvider);
      expect(items.map((i) => i.title), ['Хліб', 'Молоко']);

      await n.toggle(items.first.id);
      expect(c.read(extraItemsValueProvider).first.checked, isTrue);

      // A new session reads the same list.
      final again = ProviderContainer();
      addTearDown(again.dispose);
      expect((await again.read(extraItemsProvider.future)).map((i) => i.title), ['Хліб', 'Молоко']);

      await n.clearChecked();
      items = c.read(extraItemsValueProvider);
      expect(items.map((i) => i.title), ['Молоко']);
      await n.remove(items.single.id);
      expect(c.read(extraItemsValueProvider), isEmpty);
    });

    test('the list does not grow past the maximum', () async {
      SharedPreferences.setMockInitialValues({'shopping_extras_v1': encodeExtras([
        for (var i = 0; i < maxExtraItems; i++) ExtraItem(id: 'i$i', title: 'Товар $i'),
      ])});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(extraItemsProvider.future);
      expect(await c.read(extraItemsProvider.notifier).add('Ще одне'), isFalse);
      expect(c.read(extraItemsValueProvider).length, maxExtraItems);
    });
  });
}
