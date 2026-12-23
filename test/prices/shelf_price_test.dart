import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/prices/domain/price.dart';

Price _price(int kop, {int? regular, int milli = 100}) => Price(
      ingredientId: 'beet',
      storeId: 'silpo_kyiv',
      cityId: 'kyiv',
      price: Money(kop),
      regularPrice: regular == null ? null : Money(regular),
      packSize: Quantity.of(milli, Unit.g),
      observedAt: DateTime(2026, 12, 20),
      sourceType: PriceSourceType.siteCollection,
      sourceRef: 'silpo.ua',
      confidence: Confidence.high,
    );

void main() {
  group('regular price (E10)', () {
    test('promo: shelf price is the regular one, hasPromo is true', () {
      final p = _price(8000, regular: 10000);
      expect(p.hasPromo, isTrue);
      expect(p.shelfPrice, const Money(10000));
    });

    test('no regular price: shelf price is the price, no promo', () {
      final p = _price(8000);
      expect(p.hasPromo, isFalse);
      expect(p.shelfPrice, const Money(8000));
    });

    test('regular price equal to price is not a promo', () {
      final p = _price(8000, regular: 8000);
      expect(p.hasPromo, isFalse);
      expect(p.shelfPrice, const Money(8000));
    });

    test('per-unit comparison uses shelf prices', () {
      // Promo 80 (shelf 100) per 100 g against a plain 90 per 100 g: not cheaper.
      final promo = _price(8000, regular: 10000);
      final plain = _price(9000);
      expect(promo.isCheaperPerUnitThan(plain), isFalse);
      expect(plain.isCheaperPerUnitThan(promo), isTrue);
    });
  });
}
