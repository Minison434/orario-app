import '../../../core/money/money.dart';
import '../../../core/units/quantity.dart';
import '../../prices/domain/price.dart';
import '../../recipes/domain/ingredient.dart';
import '../../../core/l10n/uk_compare.dart';

enum ShoppingIssue { none, noPrice, unitMismatch }

class ShoppingItem {
  const ShoppingItem({
    required this.ingredientId,
    required this.name,
    required this.aisle,
    required this.needed,
    required this.issue,
    this.price,
    this.packs,
    this.cost,
    this.alternate,
  });

  final String ingredientId;
  final String name;
  final Aisle aisle;

  /// Total needed, merged from all recipes.
  final Quantity needed;

  /// The same quantity in the other measure (pieces <-> grams), when the
  /// ingredient has a piece weight; used so a mark works in either measure.
  final Quantity? alternate;
  final ShoppingIssue issue;

  /// Chosen price (null when [issue] is not none).
  final Price? price;

  /// Whole packs to buy: max(minimum order, ceil(needed / pack size)).
  final int? packs;

  /// packs * pack price.
  final Money? cost;

  /// What is actually ordered: packs * pack size (null without a price).
  Quantity? get ordered => packs == null || price == null
      ? null
      : Quantity(price!.packSize.milli * packs!, price!.packSize.dimension);

  /// What stays after cooking: ordered - needed (never negative).
  Quantity? get leftover {
    final o = ordered;
    if (o == null) return null;
    final left = o.milli - needed.milli;
    return Quantity(left < 0 ? 0 : left, o.dimension);
  }
}

class ShoppingList {
  const ShoppingList({required this.items, this.atHome = const [], this.hasUnreadLines = false});

  final List<ShoppingItem> items;

  /// Needed by the plan but at home already: not bought, so without price,
  /// packs and cost.
  final List<ShoppingItem> atHome;

  /// A dish in the list has lines that were not read, so the sum is a lower bound.
  final bool hasUnreadLines;

  /// Cost of whole packs for every priced item.
  Money get purchaseTotal => items.fold(
        Money.zero,
        (sum, item) => item.cost == null ? sum : sum + item.cost!,
      );

  bool get hasIssues => items.any((i) => i.issue != ShoppingIssue.none);

  /// Items grouped by aisle in enum order, names sorted inside a group.
  Map<Aisle, List<ShoppingItem>> get byAisle {
    final map = <Aisle, List<ShoppingItem>>{};
    for (final aisle in Aisle.values) {
      final group = items.where((i) => i.aisle == aisle).toList()
        ..sort((a, b) => compareUk(a.name, b.name));
      if (group.isNotEmpty) map[aisle] = group;
    }
    return map;
  }
}
