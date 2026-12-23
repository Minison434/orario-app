import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';

/// Guards the protein / fat / carbs data (from USDA SR Legacy, see
/// docs/calorie-audit.md, section БЖУ). Seed values are the reference values
/// rounded to one decimal; 4P + 9F + 4C should match kcalPer100g within 15%.
///
/// Products that fail the energy check are listed in [exceptions] with the reason.
/// Every listed product must still fail, so stale entries break the test.
const exceptions = <String, String>{
  'cabbage': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'tomato': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'cucumber': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'dill': 'herb: fibre and water, Atwater factors overstate energy',
  'parsley': 'herb: fibre and water, Atwater factors overstate energy',
  'mushrooms': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'zucchini': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'lemon': 'organic acids (citric acid) give energy that Atwater factors do not count',
  'cottage_cheese': 'kcal 121 is for 5% cottage cheese; macros are from creamed 4.3% USDA entry',
  'black_pepper': 'spice: fibre-rich, Atwater factors overstate energy',
  'tomato_paste': 'concentrated tomato: fibre and sugars, Atwater sum differs from USDA kcal',
  'bay_leaf': 'spice: fibre-rich, Atwater factors overstate energy',
  'baking_powder': 'leavening agent: mineral salts, almost no energy; Atwater factors do not apply',
  'lettuce': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'ham': 'kcal differs from Atwater sum by more than 15%; see docs/calorie-audit.md (doubtful pairs)',
  'vinegar': 'organic acids (acetic acid) give energy that Atwater factors do not count',
  'mustard': 'kcal differs from Atwater sum by more than 15%; see docs/calorie-audit.md (doubtful pairs)',
  'ketchup': 'sugar-based condiment: kcal differs from Atwater sum by more than 15%',
  'chickpeas': 'canned pulses: kcal differs from Atwater sum by more than 15% (fibre, brine)',
  'yeast': 'fibre-like cell-wall compounds and ash; Atwater factors overstate energy',
  'cocoa': 'cocoa powder: most carbs are fibre, not counted as energy',
  'cinnamon': 'spice: fibre-rich, Atwater factors overstate energy',
  'paprika': 'spice: fibre-rich, Atwater factors overstate energy',
  'broccoli': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'eggplant': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'pumpkin': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'spring_onion': 'low-kcal vegetable: Atwater factors overstate fibre energy',
  'frozen_berries': 'kcal differs from Atwater sum by more than 15%; see docs/calorie-audit.md (doubtful pairs)',
  'curry_powder': 'spice: fibre-rich, Atwater factors overstate energy',
  'chili_flakes': 'spice: fibre-rich, Atwater factors overstate energy',
};

double _round1(num v) => (v * 10).round() / 10;

void main() {
  final ingredientsJson = File('assets/seed/ingredients.json').readAsStringSync();
  final ingredients = (jsonDecode(ingredientsJson) as List).cast<Map<String, dynamic>>();
  final reference =
      jsonDecode(File('test/data/usda_reference.json').readAsStringSync()) as Map<String, dynamic>;

  test('every ingredient has the three macro keys; only rice_paper has none', () {
    final withoutData = <String>{};
    for (final i in ingredients) {
      final id = i['id'] as String;
      for (final key in ['proteinPer100g', 'fatPer100g', 'carbsPer100g']) {
        expect(i.containsKey(key), isTrue, reason: '$id has no $key');
        final v = i[key];
        if (v == null) {
          withoutData.add(id);
        } else {
          expect(v, isA<num>(), reason: '$id $key is not a number');
        }
      }
    }
    expect(withoutData, {'rice_paper'});
    final note = reference['rice_paper'] as Map<String, dynamic>;
    expect(note['macrosNote'], isA<String>());
    expect(note['protein'], isNull);
  });

  test('seed macros equal the USDA reference values rounded to one decimal', () {
    for (final i in ingredients) {
      final id = i['id'] as String;
      final ref = reference[id] as Map<String, dynamic>;
      if (i['proteinPer100g'] == null) continue;
      for (final pair in {
        'proteinPer100g': 'protein',
        'fatPer100g': 'fat',
        'carbsPer100g': 'carbs',
      }.entries) {
        final seed = (i[pair.key] as num).toDouble();
        final label = pair.value == 'fat' ? ref['labelFat'] : null; // from the shop label, like the kcal
        final usda = ((label ?? ref[pair.value]) as num).toDouble();
        expect(seed, closeTo(_round1(usda), 0.05 + 1e-9), reason: '$id ${pair.key}');
        expect(seed, inInclusiveRange(0, 100), reason: '$id ${pair.key}');
      }
    }
  });

  test('4P + 9F + 4C matches kcalPer100g within 15%, except listed products', () {
    final failing = <String>{};
    for (final i in ingredients) {
      final id = i['id'] as String;
      if (i['proteinPer100g'] == null) continue;
      final p = (i['proteinPer100g'] as num).toDouble();
      final f = (i['fatPer100g'] as num).toDouble();
      final c = (i['carbsPer100g'] as num).toDouble();
      final kcal = (i['kcalPer100g'] as int).toDouble();
      final energy = 4 * p + 9 * f + 4 * c;
      if ((energy - kcal).abs() > 0.15 * kcal) failing.add(id);
    }
    expect(failing.difference(exceptions.keys.toSet()), isEmpty,
        reason: 'unlisted products fail the energy check');
    for (final id in exceptions.keys) {
      expect(failing, contains(id), reason: '$id is listed but passes the energy check; remove it');
    }
  });

  test('parseIngredients reads the macros and keeps null when absent', () {
    final parsed = parseIngredients('''
[
  {"id": "a", "name": "A", "aisle": "produce", "kcalPer100g": 77,
   "proteinPer100g": 2.1, "fatPer100g": 0.1, "carbsPer100g": 17.5, "allergens": []},
  {"id": "b", "name": "B", "aisle": "produce", "kcalPer100g": 10, "allergens": []}
]''');
    expect(parsed['a']!.proteinPer100g, 2.1);
    expect(parsed['a']!.fatPer100g, 0.1);
    expect(parsed['a']!.carbsPer100g, 17.5);
    expect(parsed['b']!.proteinPer100g, isNull);
    expect(parsed['b']!.fatPer100g, isNull);
    expect(parsed['b']!.carbsPer100g, isNull);

    final real = parseIngredients(ingredientsJson);
    expect(real['rice_paper']!.proteinPer100g, isNull);
    expect(real['potato']!.carbsPer100g, closeTo(17.5, 1e-9));
  });
}
