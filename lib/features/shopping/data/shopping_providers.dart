import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/units/quantity.dart';
import '../../family_group/data/data_scope.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../recipes/data/seed_repository.dart';
import '../domain/checked_store.dart';
import '../domain/shopping_list.dart';
import 'local_checked_store.dart';
import 'pantry_provider.dart';
import 'shopping_period.dart';

/// Shopping list for the shopping period; null while loading.
final shoppingListProvider = Provider<ShoppingList?>((ref) {
  final plan = ref.watch(mealPlanProvider).value;
  final builder = ref.watch(shoppingBuilderProvider);
  // Null while the pantry loads, so the default set never shows for a person
  // who changed it.
  final pantry = ref.watch(pantryProvider);
  if (!pantry.hasValue && !pantry.hasError) return null;
  if (plan == null || builder == null) return null;
  return builder.build(
    plan,
    cityId: ref.watch(selectedCityProvider).id,
    range: ref.watch(shoppingRangeProvider),
  );
});

String _d(DateTime d) =>
    '${d.year}${d.month.toString().padLeft(2, '0')}${d.day.toString().padLeft(2, '0')}';

/// Mark format of the firestore rules: `<range>|<ingredientId>-q<milli>|<dimension>`.
/// Old marks were `<range>|<ingredientId>|<dimension>` (see [legacyItemKey]).
String _rangePart(DateRange range) => '${_d(range.start)}-${_d(range.end)}';

/// Key of a list line: the period, the ingredient with the bought quantity,
/// and its measure. A line is "bought" for that period and quantity.
String itemKey(DateRange range, ShoppingItem item) =>
    '${_rangePart(range)}|${item.ingredientId}-q${item.needed.milli}|${item.needed.dimension.name}';

/// Key used before the quantity was part of the mark. Still honoured.
String legacyItemKey(DateRange range, ShoppingItem item) =>
    '${_rangePart(range)}|${item.ingredientId}|${item.needed.dimension.name}';

/// Quantity (milli) stored in a new-style mark, null for a legacy or other key.
int? _markQuantity(String key) {
  final parts = key.split('|');
  if (parts.length != 3) return null;
  final m = RegExp(r'^(.*)-q(\d+)$').firstMatch(parts[1]);
  return m == null ? null : int.parse(m.group(2)!);
}

/// True if [key] is a mark of this line for this range in measure [dim], any
/// quantity (legacy key included).
bool _isMarkIn(String key, DateRange range, ShoppingItem item, Dimension dim) {
  if (key == '${_rangePart(range)}|${item.ingredientId}|${dim.name}') return true;
  final parts = key.split('|');
  if (parts.length != 3) return false;
  if (parts[0] != _rangePart(range)) return false;
  if (parts[2] != dim.name) return false;
  final q = _markQuantity(key);
  if (q == null) return false;
  final id = parts[1].substring(0, parts[1].length - '-q$q'.length);
  return id == item.ingredientId;
}

/// True if [key] is a mark of this line for this range, in its own measure or
/// in the alternate one, any quantity.
bool _isLineMark(String key, DateRange range, ShoppingItem item) =>
    _isMarkIn(key, range, item, item.needed.dimension) ||
    (item.alternate != null && _isMarkIn(key, range, item, item.alternate!.dimension));

/// Whether the line is bought: its legacy mark exists, or a mark with at
/// least the needed quantity (in its own measure, or in the alternate one
/// with a 1 milli tolerance). Less than needed stays unbought.
bool isBought(Set<String> marks, DateRange range, ShoppingItem item) {
  if (marks.contains(legacyItemKey(range, item))) return true;
  final alt = item.alternate;
  if (alt != null &&
      marks.contains('${_rangePart(range)}|${item.ingredientId}|${alt.dimension.name}')) {
    return true;
  }
  return marks.any((k) {
    final q = _markQuantity(k);
    if (q == null) return false;
    if (_isMarkIn(k, range, item, item.needed.dimension)) return q >= item.needed.milli;
    if (alt != null && _isMarkIn(k, range, item, alt.dimension)) return q >= alt.milli - 1;
    return false;
  });
}

/// All stored marks of this line (legacy and new, any quantity, both measures).
List<String> marksOf(Set<String> marks, DateRange range, ShoppingItem item) =>
    [for (final k in marks) if (_isLineMark(k, range, item)) k];

/// Where the marks are stored: on this device, or shared in the family group.
final checkedStoreProvider = Provider<CheckedStore>((ref) => switch (ref.watch(dataScopeProvider)) {
      PersonalScope() => const LocalCheckedStore(),
      GroupScope(:final groupId) => ref.watch(groupDataFactoryProvider)!.checked(groupId),
      WaitingScope() => const BlockedCheckedStore(),
      FailedScope(:final error) => BlockedCheckedStore(error),
    });

/// Which lines the user has already bought, kept durable by the [CheckedStore].
class CheckedItemsNotifier extends AsyncNotifier<Set<String>> {
  @override
  Future<Set<String>> build() {
    final first = Completer<Set<String>>();
    final sub = ref.watch(checkedStoreProvider).watch().listen(
      (keys) {
        if (!first.isCompleted) {
          first.complete(keys);
        } else {
          state = AsyncData(keys); // a change that came from the store
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!first.isCompleted) {
          first.completeError(error, stack);
        } else {
          state = AsyncError(error, stack);
        }
      },
    );
    ref.onDispose(sub.cancel);
    return first.future;
  }

  Future<void> toggle(String key) async {
    final next = {...?state.value};
    final nowChecked = !next.remove(key);
    if (nowChecked) next.add(key);
    state = AsyncData(next);
    await ref.read(checkedStoreProvider).setChecked(key, nowChecked);
  }

  /// Marks the line bought at its current quantity, or unmarks it. Removes
  /// every earlier mark of the line first.
  Future<void> setBought(DateRange range, ShoppingItem item, bool bought) async {
    final current = {...?state.value};
    final old = marksOf(current, range, item);
    final mark = itemKey(range, item);
    final addMark = bought && !old.contains(mark);
    current.removeAll(old);
    if (bought) current.add(mark);
    state = AsyncData(current);
    // Start every write before awaiting any: Firestore completes a write only
    // on server ack, so a sequential await would stall offline after removal.
    final store = ref.read(checkedStoreProvider);
    final writes = <Future<void>>[
      if (addMark) store.setChecked(mark, true),
      for (final k in old)
        if (!(bought && k == mark)) store.setChecked(k, false),
    ];
    await Future.wait(writes);
  }

  /// Converts legacy marks of [items] to the quantity format (same meaning:
  /// bought at the current quantity). No-op when there are none.
  Future<void> upgradeLegacy(DateRange range, Iterable<ShoppingItem> items) async {
    final current = {...?state.value};
    final changes = <(String, String)>[];
    for (final item in items) {
      final legacy = legacyItemKey(range, item);
      if (!current.contains(legacy)) continue;
      final mark = itemKey(range, item);
      current.remove(legacy);
      current.add(mark);
      changes.add((legacy, mark));
    }
    if (changes.isEmpty) return;
    state = AsyncData(current);
    // All adds first, then removals; all started before any await (see setBought).
    final store = ref.read(checkedStoreProvider);
    final writes = <Future<void>>[
      for (final (_, mark) in changes) store.setChecked(mark, true),
      for (final (legacy, _) in changes) store.setChecked(legacy, false),
    ];
    await Future.wait(writes);
  }
}

final checkedItemsProvider =
    AsyncNotifierProvider<CheckedItemsNotifier, Set<String>>(
        CheckedItemsNotifier.new);
