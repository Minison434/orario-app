import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Guards the calorie audit (DATA-001): every ingredient has a USDA reference
/// and stays within 10% (or 5 kcal) of it, unless it is flagged as brand
/// dependent in docs/calorie-audit.md.
void main() {
  final ingredients =
      (jsonDecode(File('assets/seed/ingredients.json').readAsStringSync()) as List).cast<Map<String, dynamic>>();
  final reference =
      jsonDecode(File('test/data/usda_reference.json').readAsStringSync()) as Map<String, dynamic>;

  test('every ingredient has a USDA reference and a calorie value', () {
    for (final i in ingredients) {
      expect(reference.containsKey(i['id']), isTrue, reason: '${i['id']} has no USDA reference');
      expect(i['kcalPer100g'], isA<int>(), reason: '${i['id']} has no kcal');
    }
    expect(reference.length, ingredients.length);
  });

  test('calories stay close to USDA unless flagged as brand dependent', () {
    for (final i in ingredients) {
      final ref = reference[i['id']] as Map<String, dynamic>;
      if (ref['status'] == 'varies') continue;
      final ours = (i['kcalPer100g'] as int).toDouble();
      final usda = (ref['usda'] as num).toDouble();
      final diff = (ours - usda).abs();
      final ok = diff <= 5 || diff / usda <= 0.10;
      expect(ok, isTrue, reason: '${i['id']}: ours $ours vs USDA $usda');
    }
  });

}
