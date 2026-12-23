import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/portion/domain/portion_profile.dart';

void main() {
  levelTests();
  group('DishGroup', () {
    test('has the standard (100 percent) amounts', () {
      expect(DishGroup.potatoCutlet.standardAmount, 310);
      expect(DishGroup.soup.standardAmount, 350);
      expect(DishGroup.pasta.standardAmount, 200);
      expect(DishGroup.porridge.standardAmount, 250);
      expect(DishGroup.salad.standardAmount, 200);
    });
  });

  group('PortionProfile', () {
    test('default profile is 100 percent everywhere', () {
      const p = PortionProfile();
      for (final g in DishGroup.values) {
        expect(p.percentFor(g), 100);
      }
      expect(p.average, 100);
    });

    test('withPercent changes one group and keeps the others', () {
      final p = const PortionProfile().withPercent(DishGroup.soup, 150);
      expect(p.percentFor(DishGroup.soup), 150);
      expect(p.percentFor(DishGroup.salad), 100);
    });

    test('withPercent clamps to the 50..200 range', () {
      const p = PortionProfile();
      expect(p.withPercent(DishGroup.soup, 10).percentFor(DishGroup.soup), 50);
      expect(p.withPercent(DishGroup.soup, 999).percentFor(DishGroup.soup), 200);
      expect(p.withPercent(DishGroup.soup, 50).percentFor(DishGroup.soup), 50);
      expect(p.withPercent(DishGroup.soup, 200).percentFor(DishGroup.soup), 200);
    });

    test('withPercent does not change the original', () {
      const p = PortionProfile();
      p.withPercent(DishGroup.soup, 150);
      expect(p.percentFor(DishGroup.soup), 100);
    });

    test('average is the rounded mean of all groups', () {
      var p = const PortionProfile();
      p = p.withPercent(DishGroup.potatoCutlet, 150);
      p = p.withPercent(DishGroup.soup, 50);
      p = p.withPercent(DishGroup.pasta, 100);
      p = p.withPercent(DishGroup.porridge, 100);
      p = p.withPercent(DishGroup.salad, 101);
      // (150 + 50 + 100 + 100 + 101) / 5 = 100.2
      expect(p.average, 100);
      expect(p.withPercent(DishGroup.salad, 105).average, 101); // 101 exactly
    });

    test('gramsFor scales the standard amount by the percent', () {
      const p = PortionProfile();
      expect(p.gramsFor(DishGroup.soup), 350);
      expect(p.gramsFor(DishGroup.potatoCutlet), 310);
      expect(p.withPercent(DishGroup.soup, 150).gramsFor(DishGroup.soup), 525);
      expect(p.withPercent(DishGroup.pasta, 75).gramsFor(DishGroup.pasta), 150);
      // 250 * 0.85 = 212.5 rounds to 213
      expect(p.withPercent(DishGroup.porridge, 85).gramsFor(DishGroup.porridge), 213);
    });

    test('percentFromGrams is the inverse and clamps', () {
      expect(PortionProfile.percentFromGrams(DishGroup.soup, 350), 100);
      expect(PortionProfile.percentFromGrams(DishGroup.soup, 525), 150);
      expect(PortionProfile.percentFromGrams(DishGroup.soup, 10), 50);
      expect(PortionProfile.percentFromGrams(DishGroup.soup, 5000), 200);
      expect(PortionProfile.percentFromGrams(DishGroup.pasta, 150), 75);
    });

    test('json round trip keeps all values', () {
      var p = const PortionProfile();
      p = p.withPercent(DishGroup.soup, 120).withPercent(DishGroup.salad, 70);
      final back = PortionProfile.fromJson(p.toJson());
      for (final g in DishGroup.values) {
        expect(back.percentFor(g), p.percentFor(g));
      }
      expect(p.toJson()['v'], 1);
    });

    test('fromJson accepts a double that is a whole number', () {
      final p = PortionProfile.fromJson({
        'v': 1,
        'percent': {'soup': 120.0},
      });
      expect(p.percentFor(DishGroup.soup), 120);
    });

    test('fromJson clamps out of range values', () {
      final p = PortionProfile.fromJson({
        'v': 1,
        'percent': {'soup': 900, 'salad': 3},
      });
      expect(p.percentFor(DishGroup.soup), 200);
      expect(p.percentFor(DishGroup.salad), 50);
    });

    test('fromJson ignores unknown keys and bad values', () {
      final p = PortionProfile.fromJson({
        'v': 1,
        'percent': {'soup': 'many', 'pizza': 150, 'pasta': null, 'porridge': 130},
      });
      expect(p.percentFor(DishGroup.soup), 100);
      expect(p.percentFor(DishGroup.pasta), 100);
      expect(p.percentFor(DishGroup.porridge), 130);
    });

    test('fromJson survives garbage input', () {
      expect(PortionProfile.fromJson({}).average, 100);
      expect(PortionProfile.fromJson({'percent': 'x'}).average, 100);
      expect(PortionProfile.fromJson({'v': 1, 'percent': null}).average, 100);
      expect(PortionProfile.fromJson({'percent': {1: 120, 'soup': 130}}).percentFor(DishGroup.soup), 130);
    });
  });
}

void levelTests() {
  group('portion levels', () {
    test('there are 10 steps from 50 to 200 percent with 100 in the middle', () {
      expect([for (var l = 0; l < portionLevelCount; l++) portionPercentForLevel(l)],
          [50, 67, 83, 100, 117, 133, 150, 167, 183, 200]);
    });

    test('out of range steps are clamped', () {
      expect(portionPercentForLevel(-3), 50);
      expect(portionPercentForLevel(99), 200);
    });

    test('nearest step for any percent', () {
      expect(portionLevelForPercent(100), 3);
      expect(portionLevelForPercent(50), 0);
      expect(portionLevelForPercent(200), 9);
      expect(portionLevelForPercent(108), 3);
      expect(portionLevelForPercent(110), 4);
      expect(portionLevelForPercent(1000), 9);
    });
  });
}
