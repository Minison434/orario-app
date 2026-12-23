import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';

void main() {
  group('Money', () {
    test('stores kopecks and formats', () {
      expect(const Money.uah(20).kopecks, 2000);
      expect(const Money.uah(12, 5).toString(), '12.05 грн');
      expect(const Money(-250).toString(), '-2.50 грн');
    });

    test('adds, subtracts and multiplies by whole numbers', () {
      expect(const Money.uah(3) + const Money.uah(2, 50), const Money(550));
      expect(const Money.uah(5) - const Money.uah(2), const Money.uah(3));
      expect(const Money.uah(7).times(3), const Money.uah(21));
    });

    test('rounds half up to a kopeck', () {
      // 1.00 / 3 = 0.333... -> 0.33, 2 / 3 = 0.666... -> 0.67
      expect(const Money.uah(1).timesRatio(1, 3), const Money(33));
      expect(const Money.uah(1).timesRatio(2, 3), const Money(67));
      // 0.05 * 1/2 = 0.025 -> 0.03 (half up)
      expect(const Money(5).timesRatio(1, 2), const Money(3));
      expect(const Money(7).dividedBy(2), const Money(4));
    });

    test('roundDiv and ceilDiv', () {
      expect(roundDiv(5, 2), 3);
      expect(roundDiv(4, 2), 2);
      expect(ceilDiv(1000, 1000), 1);
      expect(ceilDiv(1001, 1000), 2);
      expect(ceilDiv(0, 1000), 0);
    });
  });

  group('Quantity', () {
    test('normalizes units to milli-base units', () {
      expect(Quantity.of(1, Unit.kg).milli, 1000000);
      expect(Quantity.of(250, Unit.g).milli, 250000);
      expect(Quantity.of(0.5, Unit.l), Quantity.of(500, Unit.ml));
      expect(Quantity.of(2, Unit.tbsp), Quantity.of(30, Unit.ml));
      expect(Quantity.of(3, Unit.tsp), Quantity.of(15, Unit.ml));
      expect(Quantity.of(0.5, Unit.pcs).milli, 500);
    });

    test('adds only the same dimension', () {
      final sum = Quantity.of(1, Unit.kg) + Quantity.of(500, Unit.g);
      expect(sum, Quantity.of(1500, Unit.g));
      expect(
        () => Quantity.of(1, Unit.kg) + Quantity.of(1, Unit.l),
        throwsArgumentError,
      );
    });

    test('scales by portions / servings without float errors', () {
      final q = Quantity.of(600, Unit.g).scale(2, 4);
      expect(q, Quantity.of(300, Unit.g));
      // 100 g for 3 servings, 1 portion -> 33.333 g
      expect(Quantity.of(100, Unit.g).scale(1, 3).milli, 33333);
    });

    test('converts mass and volume only with density', () {
      final oil = Quantity.of(30, Unit.ml);
      expect(oil.convertTo(Dimension.mass), isNull);
      expect(
        oil.convertTo(Dimension.mass, gramsPerLiter: 920),
        Quantity.of(27.6, Unit.g),
      );
      expect(
        Quantity.of(920, Unit.g).convertTo(Dimension.volume, gramsPerLiter: 920),
        Quantity.of(1, Unit.l),
      );
      expect(
        Quantity.of(2, Unit.pcs).convertTo(Dimension.mass, gramsPerLiter: 920),
        isNull,
      );
      expect(oil.convertTo(Dimension.volume), oil);
    });
  });
}
