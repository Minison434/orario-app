import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/presentation/shopping_amounts.dart';
import 'package:my_app/features/shopping/presentation/shopping_text.dart';

/// [packs] packs of [grams] each.
ShoppingItem bought(int packs, int grams) {
  final size = Quantity(grams * 1000, Dimension.mass);
  return ShoppingItem(
    ingredientId: 'x',
    name: 'x',
    aisle: Aisle.other,
    needed: size,
    issue: ShoppingIssue.none,
    price: Price(
      ingredientId: 'x',
      storeId: 'silpo_kyiv',
      cityId: 'kyiv',
      price: const Money(100),
      packSize: size,
      observedAt: DateTime.utc(2026, 10, 1),
      sourceType: PriceSourceType.siteCollection,
      sourceRef: 'silpo',
      confidence: Confidence.high,
    ),
    packs: packs,
    cost: Money(packs * 100),
  );
}

Quantity g(int milli) => Quantity(milli, Dimension.mass);
Quantity ml(int milli) => Quantity(milli, Dimension.volume);
Quantity pcs(int milli) => Quantity(milli, Dimension.count);

void main() {
  test('weighed goods are one number', () {
    expect(buyText(bought(6, 100)), '600 г');
    expect(buyText(bought(12, 100)), '1,2 кг');
    expect(buyText(bought(1, 100)), '100 г');
  });

  test('packaged goods name the packs only when more than one', () {
    expect(buyText(bought(1, 1000)), '1 кг');
    expect(buyText(bought(2, 350)), '2 × 350 г');
  });

  test('the text for a messenger shows amounts as the screen does', () {
    String text(ShoppingItem item) => shoppingListText(
          list: ShoppingList(items: [item]),
          range: DateRange.week(DateTime.utc(2026, 10, 14)),
          checked: const {},
          title: 'Купити',
        )!;

    expect(text(bought(10, 100)), contains('• x: 1 кг\n'));
    expect(text(bought(2, 350)), contains('• x: 2 × 350 г\n'));
  });

  test('pieces: needed goes up, leftover goes down', () {
    expect(neededText(pcs(750)), '1 шт');
    expect(neededText(pcs(2000)), '2 шт');
    expect(leftoverText(pcs(9250)), '9 шт');
    expect(leftoverText(pcs(750)), '0 шт');
  });

  test('grams and millilitres are rounded and marked', () {
    expect(neededText(g(733880)), '≈ 735 г');
    expect(neededText(g(750)), '≈ 1 г');
    expect(neededText(g(9200)), '≈ 10 г');
    expect(leftoverText(g(266120)), '≈ 265 г');
    expect(leftoverText(ml(12000)), '≈ 10 мл');
  });

  test('exact numbers and zero stay as they are', () {
    expect(neededText(g(150000)), '150 г');
    expect(neededText(g(7000)), '7 г');
    expect(leftoverText(ml(1500000)), '1,5 л');
    expect(leftoverText(g(0)), '0 г');
    expect(neededText(pcs(0)), '0 шт');
  });
}
