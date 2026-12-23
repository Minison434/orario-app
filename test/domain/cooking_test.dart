import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/recipes/domain/cooking.dart';

void main() {
  group('water in steps', () {
    test('is scaled to the chosen portions', () {
      expect(renderStep('Залийте {w:2000} води.', 4, 4), 'Залийте 2 л води.');
      expect(renderStep('Залийте {w:2000} води.', 2, 4), 'Залийте 1 л води.');
      expect(renderStep('Залийте {w:2000} води.', 6, 4), 'Залийте 3 л води.');
      expect(renderStep('Додайте {w:300} води.', 2, 4), 'Додайте 150 мл води.');
    });

    test('is rounded to sensible values and text without tokens is kept', () {
      expect(formatVolume(330), '350 мл');
      expect(formatVolume(1500), '1,5 л');
      expect(formatVolume(20), '50 мл');
      expect(renderStep('Просто текст.', 3, 4), 'Просто текст.');
    });
  });

  group('vessel size', () {
    const pot = Vessel(kind: VesselKind.pot, size: 3);
    test('grows with the portions and rounds up to a shop size', () {
      expect(pot.scaled(4, 4).size, 3);
      expect(pot.scaled(2, 4).size, 1.5); // exactly 1.5 l needed
      expect(pot.scaled(6, 4).size, 5); // 4.5 l needed -> 5 l pot
      expect(pot.scaled(1, 4).size, 1); // 0.75 l needed -> 1 l pot
    });

    test('very large amounts use several of the biggest pot', () {
      final big = pot.scaled(20, 4); // 15 l needed
      expect(big.size, 10);
      expect(big.count, 2);
    });

    test('a pan grows by diameter, not by volume', () {
      const pan = Vessel(kind: VesselKind.pan, size: 24);
      expect(pan.scaled(4, 4).size, 24);
      expect(pan.scaled(8, 4).size, 32); // 24*sqrt(2)=33.9 is beyond 32: two pans
      expect(pan.scaled(8, 4).count, 2);
      expect(pan.scaled(2, 4).size, 18); // 24*0.707=17 -> 18
    });
  });

  test('a baking tray is only named, it has no size to scale', () {
    const tray = Vessel(kind: VesselKind.tray, size: 1);
    expect(tray.scaled(12, 4).count, 1);
    expect(tray.scaled(1, 4).size, 0);
  });

  test('no pot is oversized: at most 1.5 litres per serving (pasta needs room)', () {
    final list = jsonDecode(File('assets/seed/recipes.json').readAsStringSync()) as List;
    for (final r in list.cast<Map<String, dynamic>>()) {
      for (final v in ((r['vessels'] as List?) ?? const []).cast<Map<String, dynamic>>()) {
        if (v['kind'] != 'pot') continue;
        final perServing = (v['size'] as num) / (r['servings'] as int);
        expect(perServing, lessThanOrEqualTo(1.5), reason: '${r['id']}: pot ${v['size']} l for ${r['servings']} servings');
      }
    }
  });

  test('soups get a sensible amount of water: 150-500 ml per serving (puree soups need less), pot not oversized', () {
    final list = jsonDecode(File('assets/seed/recipes.json').readAsStringSync()) as List;
    for (final r in list.cast<Map<String, dynamic>>()) {
      if (!(r['categories'] as List).contains('soups')) continue;
      final servings = r['servings'] as int;
      final water = (r['steps'] as List)
          .expand((s) => RegExp(r'\{w:(\d+)\}').allMatches(s as String))
          .fold<int>(0, (a, m) => a + int.parse(m.group(1)!));
      // Cold or milk soups have their liquid in the ingredients; tomato soup gets it from the tomatoes.
      if (water == 0 || r['id'] == 'tomato_soup') continue;
      final perServing = water / servings;
      expect(perServing, inInclusiveRange(150, 500), reason: '${r['id']}: $perServing ml per serving');
      final pot = ((r['vessels'] as List).cast<Map<String, dynamic>>().firstWhere((v) => v['kind'] == 'pot'))['size'] as num;
      // A pot of more than about 1 litre per serving would look oversized.
      expect(pot / servings, lessThanOrEqualTo(1.0), reason: '${r['id']}: pot $pot l');
    }
  });
}
