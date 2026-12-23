import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/domain/store_options.dart';
import 'package:my_app/features/shopping/presentation/store_verdict.dart';

/// A line bought as [packs] packs of [kopecks] each at chain [from].
/// [kopecks] null is a line without a price.
ShoppingItem line(String id, String from, int packs, int? kopecks) {
  const pack = Quantity(1000, Dimension.mass);
  return ShoppingItem(
    ingredientId: id,
    name: id,
    aisle: Aisle.other,
    needed: pack,
    issue: kopecks == null ? ShoppingIssue.noPrice : ShoppingIssue.none,
    price: kopecks == null
        ? null
        : Price(
            ingredientId: id,
            storeId: '${from}_kyiv',
            cityId: 'kyiv',
            price: Money(kopecks),
            packSize: pack,
            observedAt: DateTime.utc(2026, 10, 1),
            sourceType: PriceSourceType.siteCollection,
            sourceRef: from,
            confidence: Confidence.high,
          ),
    packs: kopecks == null ? null : packs,
    cost: kopecks == null ? null : Money(packs * kopecks),
  );
}

StoreOption option(String chain, List<ShoppingItem> items) => StoreOption(
      chainId: chain,
      cityId: 'kyiv',
      list: ShoppingList(items: items),
      demoItems: items.where((i) => i.price != null && chainOf(i.price!) == demoChain && chain != demoChain).length,
    );

void main() {
  // A: 2 x 20,00 + 1 x 30,00 = 70,00
  final a = option('silpo', [line('x', 'silpo', 2, 2000), line('y', 'silpo', 1, 3000)]);
  // B: 2 x 25,00 + 1 x 34,84 = 84,84
  final b = option('fora', [line('x', 'fora', 2, 2500), line('y', 'fora', 1, 3484)]);

  test('the cheapest complete chain saves against the next cheapest one', () {
    expect(a.total, const Money(7000));
    expect(b.total, const Money(8484));
    expect(a.ownItems, 2);
    // 84,84 - 70,00 = 14,84
    expect(storeSaving([a, b], a), const Money(1484));
    expect(storeSaving([a, b], b), isNull);
  });

  test('a chain with a line without a price is not compared', () {
    final missing = option('fora', [line('x', 'fora', 2, 2500), line('y', 'fora', 1, null)]);
    // The unpriced line is not an own price.
    expect(missing.ownItems, 1);
    expect(storeSaving([a, missing], a), isNull);
    expect(storeSaving([a, missing], missing), isNull);
  });

  test('a demo-filled line makes a chain incomplete', () {
    final filled = option('fora', [line('x', 'fora', 2, 2500), line('y', demoChain, 1, 9900)]);
    expect(filled.ownItems, 1);
    expect(storeSaving([a, filled], a), isNull);
    expect(storeSaving([a, filled], filled), isNull);
  });

  test('an incomplete dearer chain does not change the saving', () {
    // C: 2 x 90,00 + no price = 180,00, dearer than B but incomplete.
    final c = option('novus', [line('x', 'novus', 2, 9000), line('y', 'novus', 1, null)]);
    expect(c.total, const Money(18000));
    // 84,84 - 70,00 = 14,84, not 180,00 - 70,00
    expect(storeSaving([a, b, c], a), const Money(1484));
  });

  test('three complete chains: the saving is against the second cheapest', () {
    // D: 2 x 22,00 + 1 x 31,00 = 75,00 (second cheapest after A 70,00).
    final d = option('metro', [line('x', 'metro', 2, 2200), line('y', 'metro', 1, 3100)]);
    expect(d.total, const Money(7500));
    // 75,00 - 70,00 = 5,00, not 84,84 - 70,00 = 14,84 (the dearest chain).
    expect(storeSaving([a, b, d], a), const Money(500));
    expect(storeSaving([a, b, d], b), isNull);
    expect(storeSaving([a, b, d], d), isNull);
  });

  test('equal totals save nothing', () {
    // 2 x 20,00 + 1 x 30,00 = 70,00 on both sides
    final same = option('fora', [line('x', 'fora', 2, 2000), line('y', 'fora', 1, 3000)]);
    expect(storeSaving([a, same], a), isNull);
  });

  test('a different set of products is not compared', () {
    final other = option('fora', [line('x', 'fora', 5, 2500)]);
    expect(storeSaving([a, other], a), isNull);
  });
}
