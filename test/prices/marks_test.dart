import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';
import 'package:my_app/features/shopping/domain/checked_store.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';

/// Marks kept in memory; [log] records every change the notifier writes.
class _FakeChecked implements CheckedStore {
  _FakeChecked(this.marks);

  final Set<String> marks;
  final List<String> log = [];

  @override
  Stream<Set<String>> watch() => Stream.value({...marks});

  @override
  Future<void> setChecked(String key, bool checked) async {
    log.add('$key:$checked');
    checked ? marks.add(key) : marks.remove(key);
  }
}

/// Store whose writes never complete (offline Firestore); records each call
/// synchronously when it is started.
class _HangingChecked implements CheckedStore {
  _HangingChecked(this.marks);

  final Set<String> marks;
  final List<String> log = [];

  @override
  Stream<Set<String>> watch() => Stream.value({...marks});

  @override
  Future<void> setChecked(String key, bool checked) {
    log.add('$key:$checked');
    return Completer<void>().future;
  }
}

ShoppingItem _item(int grams) => ShoppingItem(
      ingredientId: 'beet',
      name: 'Буряк',
      aisle: Aisle.produce,
      needed: Quantity.of(grams, Unit.g),
      issue: ShoppingIssue.none,
    );

final _range = DateRange.week(DateTime.utc(2026, 10, 12));
final _shopIdRule = RegExp(r'^[0-9]{8}-[0-9]{8}[|][A-Za-z0-9_-]{1,64}[|](mass|volume|count)$');

void main() {
  group('bought marks with quantity (E13)', () {
    test('new key matches the firestore rule', () {
      expect(_shopIdRule.hasMatch(itemKey(_range, _item(200))), isTrue);
      expect(itemKey(_range, _item(200)), isNot(equals(itemKey(_range, _item(100)))));
    });

    test('legacy key still counts as bought', () {
      final marks = {legacyItemKey(_range, _item(100))};
      expect(isBought(marks, _range, _item(100)), isTrue);
      expect(marksOf(marks, _range, _item(100)), marks.toList());
    });

    test('less needed than bought stays bought, more needed is not bought', () {
      final marks = {itemKey(_range, _item(200))};
      expect(isBought(marks, _range, _item(100)), isTrue);
      expect(isBought(marks, _range, _item(300)), isFalse);
    });

    test('another range does not count', () {
      final other = DateRange.week(DateTime.utc(2026, 10, 19));
      final marks = {itemKey(other, _item(100))};
      expect(isBought(marks, _range, _item(100)), isFalse);
    });

    test('upgradeLegacy converts the legacy mark to the quantity key', () async {
      final store = _FakeChecked({legacyItemKey(_range, _item(100))});
      final c = ProviderContainer(overrides: [checkedStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      await c.read(checkedItemsProvider.future);
      final n = c.read(checkedItemsProvider.notifier);

      await n.upgradeLegacy(_range, [_item(100)]);
      expect(c.read(checkedItemsProvider).value, {itemKey(_range, _item(100))});
      expect(store.marks, {itemKey(_range, _item(100))});
    });

    test('setBought replaces the earlier mark of the line', () async {
      final store = _FakeChecked({itemKey(_range, _item(100))});
      final c = ProviderContainer(overrides: [checkedStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      await c.read(checkedItemsProvider.future);
      final n = c.read(checkedItemsProvider.notifier);

      await n.setBought(_range, _item(200), true);
      expect(c.read(checkedItemsProvider).value, {itemKey(_range, _item(200))});
      expect(store.marks, {itemKey(_range, _item(200))});

      await n.setBought(_range, _item(200), false);
      expect(c.read(checkedItemsProvider).value, isEmpty);
      expect(store.marks, isEmpty);
    });

    test('upgradeLegacy starts the new mark before removing the legacy one, without waiting', () async {
      final legacy = legacyItemKey(_range, _item(100));
      final store = _HangingChecked({legacy});
      final c = ProviderContainer(overrides: [checkedStoreProvider.overrideWithValue(store)]);
      addTearDown(c.dispose);
      await c.read(checkedItemsProvider.future);
      final n = c.read(checkedItemsProvider.notifier);

      unawaited(n.upgradeLegacy(_range, [_item(100)]));
      expect(store.log, ['${itemKey(_range, _item(100))}:true', '$legacy:false']);
    });
  });
}
