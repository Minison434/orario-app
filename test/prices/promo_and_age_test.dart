import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/prices/domain/price_book.dart';

Price _price({required DateTime observedAt, int? regular}) => Price(
      ingredientId: 'beet',
      storeId: 'silpo_kyiv',
      cityId: 'kyiv',
      price: const Money(8000),
      regularPrice: regular == null ? null : Money(regular),
      packSize: Quantity.of(100, Unit.g),
      observedAt: observedAt,
      sourceType: PriceSourceType.siteCollection,
      sourceRef: 'silpo.ua',
      confidence: Confidence.high,
    );

void main() {
  final observed = DateTime(2026, 12, 1);

  test('past promo shows 14 days after observation, not on day 15', () {
    final promo = _price(observedAt: observed, regular: 10000);
    expect(showPastPromo(promo, DateTime(2026, 12, 15)), isTrue);
    expect(showPastPromo(promo, DateTime(2026, 12, 16)), isFalse);
  });

  test('no promo is never shown as a past promo', () {
    expect(showPastPromo(_price(observedAt: observed), observed), isFalse);
  });

  test('price is stale after 30 days, not at 30', () {
    expect(isPriceStale(observed, DateTime(2026, 12, 31)), isFalse);
    expect(isPriceStale(observed, DateTime(2027, 1, 1)), isTrue);
    expect(priceAgeDays(observed, DateTime(2026, 12, 31, 23, 59)), 30);
  });
}
