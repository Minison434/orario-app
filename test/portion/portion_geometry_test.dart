import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/portion/domain/portion_geometry.dart';

void main() {
  group('moundDiameterCm', () {
    test('is the base diameter at the base amount', () {
      expect(moundDiameterCm(9, 150, 150), closeTo(9, 1e-9));
    });

    test('grows with the cube root of the amount (same shape, same density)', () {
      expect(moundDiameterCm(9, 150, 1200), closeTo(18, 1e-9)); // 8x amount -> 2x diameter
      expect(moundDiameterCm(9, 150, 18.75), closeTo(4.5, 1e-9)); // 1/8 amount -> half
    });

    test('zero amount gives zero diameter', () {
      expect(moundDiameterCm(9, 150, 0), 0);
    });
  });

  group('bowlSurfaceDiameterCm', () {
    // A soup bowl for about 490 ml: inner top radius 8.5 cm, depth 4 cm, a spherical cap.
    test('matches the spherical cap model', () {
      expect(bowlSurfaceDiameterCm(175), closeTo(13.56, 0.1));
      expect(bowlSurfaceDiameterCm(350), closeTo(15.84, 0.1));
    });

    test('empty bowl has no surface', () {
      expect(bowlSurfaceDiameterCm(0), 0);
    });

    test('a full or overfull bowl is capped at the inner top diameter', () {
      expect(bowlSurfaceDiameterCm(700), closeTo(17.0, 0.01));
      expect(bowlSurfaceDiameterCm(5000), closeTo(17.0, 0.01));
    });

    test('grows with the volume until the bowl is full', () {
      var last = 0.0;
      for (var v = 50; v <= 450; v += 50) {
        final d = bowlSurfaceDiameterCm(v.toDouble());
        expect(d, greaterThan(last));
        last = d;
      }
    });
  });

  group('cutlets on the plate', () {
    test('the count follows the total mass, one cutlet is 80 g, at least one, at most four', () {
      const totals = [155, 208, 257, 310, 363, 413, 465, 517, 567, 620];
      const counts = [1, 1, 2, 2, 2, 3, 3, 3, 4, 4];
      for (var i = 0; i < totals.length; i++) {
        expect(cutletCount(totals[i]), counts[i], reason: 'total ${totals[i]}');
      }
      expect(cutletCount(10), 1);
      expect(cutletCount(5000), 4);
    });

    test('the potato gets the rest of the mass, at least 40 g', () {
      expect(mashGrams(310), 150);
      expect(mashGrams(155), 75);
      expect(mashGrams(620), 300);
      expect(mashGrams(413), 173);
      expect(mashGrams(40), 40);
    });

    test('the cutlet size is a constant', () {
      expect(cutletLengthCm, 9.5);
      expect(cutletWidthCm, 6.0);
      expect(cutletGrams, 80);
    });
  });
}
