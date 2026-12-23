import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';
import 'package:my_app/features/shopping/domain/checked_store.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';

class _FakeStore implements CheckedStore {
  final Set<String> keys = {};

  @override
  Stream<Set<String>> watch() => Stream.value(Set.of(keys));

  @override
  Future<void> setChecked(String key, bool checked) async {
    if (checked) {
      keys.add(key);
    } else {
      keys.remove(key);
    }
  }
}

final _range = DateRange.week(DateTime.utc(2026, 10, 12));

/// 200 g of beet; the same line counted in pieces is 4 pcs (50 g each).
ShoppingItem _grams({int grams = 200}) => ShoppingItem(
      ingredientId: 'beet',
      name: 'Буряк',
      aisle: Aisle.produce,
      needed: Quantity.of(grams, Unit.g),
      issue: ShoppingIssue.none,
      alternate: Quantity.of(grams ~/ 50, Unit.pcs),
    );

ShoppingItem _pcs({int pcs = 4}) => ShoppingItem(
      ingredientId: 'beet',
      name: 'Буряк',
      aisle: Aisle.produce,
      needed: Quantity.of(pcs, Unit.pcs),
      issue: ShoppingIssue.none,
      alternate: Quantity.of(pcs * 50, Unit.g),
    );

void main() {
  test('a mark in pieces counts for the same line in grams', () {
    final marks = {itemKey(_range, _pcs(pcs: 4))};
    expect(isBought(marks, _range, _grams()), isTrue);
    expect(isBought(marks, _range, _pcs(pcs: 4)), isTrue);
    expect(marksOf(marks, _range, _grams()), hasLength(1));
  });

  test('a mark with less than needed in the other measure is not bought', () {
    final marks = {itemKey(_range, _pcs(pcs: 4))};
    expect(isBought(marks, _range, _grams(grams: 250)), isFalse);
    expect(isBought(marks, _range, _pcs(pcs: 5)), isFalse);
  });

  test('unmarking removes the mark that was made in the other measure', () async {
    final store = _FakeStore();
    final container = ProviderContainer(overrides: [
      checkedStoreProvider.overrideWithValue(store),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(checkedItemsProvider.notifier);
    await container.read(checkedItemsProvider.future);

    await notifier.setBought(_range, _pcs(pcs: 4), true);
    expect(isBought(container.read(checkedItemsProvider).value!, _range, _grams()), isTrue);

    await notifier.setBought(_range, _grams(), false);
    expect(container.read(checkedItemsProvider).value, isEmpty);
    expect(store.keys, isEmpty);
  });
}
