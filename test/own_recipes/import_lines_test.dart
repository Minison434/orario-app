// ignore_for_file: avoid_print

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/domain/ingredient_line.dart';
import 'package:my_app/features/own_recipes/domain/known_products.dart';
import 'package:my_app/features/own_recipes/domain/recipe_text.dart';

// Measures how many ordinary import lines the parser + catalog match recognize.
// Line format in import_lines.txt: `строка | ожидаемый_id` ('-' = should not be recognized).
void main() {
  test('import lines: product recognition report', () {
    final lines = File('test/own_recipes/import_lines.txt')
        .readAsLinesSync()
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .toList();

    final catalogList =
        jsonDecode(File('assets/seed/ingredients.json').readAsStringSync()) as List<dynamic>;
    final catalog = <String, String>{
      for (final e in catalogList)
        (e as Map<String, dynamic>)['id'] as String: e['name'] as String,
    };

    // Products the catalog does not have are read from the known-products dictionary.
    final known = KnownProducts.parse(File('assets/seed/known_products.json').readAsStringSync());

    final total = lines.length;
    var recognized = 0;
    var falseCount = 0;
    final report = <String>[];

    for (final entry in lines) {
      final idx = entry.lastIndexOf(' | ');
      final line = idx < 0 ? entry : entry.substring(0, idx).trim();
      final expected = idx < 0 ? '-' : entry.substring(idx + 3).trim();

      final parsed = parseIngredientLine(line);
      final got = parsed == null ? null : matchCatalog(parsed.name, catalog) ?? known.find(parsed.name)?.id;

      final isRecognized = expected != '-' && got == expected;
      final isFalse = got != null && got != expected;

      if (isRecognized) recognized++;
      if (isFalse) {
        falseCount++;
        report.add('IMPORT FALSE $line: got $got want $expected');
      }
      if (expected != '-' && !isRecognized) {
        report.add('IMPORT MISS $line (want $expected)');
      }
    }

    final percent = total == 0 ? 0 : (recognized * 100 / total).round();
    print('IMPORT recognized $recognized/$total ($percent%) false $falseCount');
    for (final r in report) {
      print(r);
    }

    expect(total, 180);
    expect(falseCount, 0);
    expect(recognized / total, greaterThanOrEqualTo(0.95));
  });
}
