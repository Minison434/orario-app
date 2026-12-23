// ignore_for_file: avoid_print
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'auto_plan_grid.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the same variant gives the same plan under a tight budget', () async {
    Future<List<String>> ids() async {
      final stats = await runGrid(
        people: const [2],
        budgets: const [2000],
        starts: [DateTime.utc(2026, 12, 21)],
        snacks: const [false],
        variants: const [1],
        restrictions: const ['без ограничений'],
      );
      return stats.single.recipeIds;
    }

    expect(await ids(), await ids());
  }, timeout: const Timeout(Duration(minutes: 2)));

  test('full grid', () async {
    await runFullReport();
  },
      timeout: const Timeout(Duration(minutes: 10)),
      skip: Platform.environment['ORARIO_PLAN_GRID'] != '1');
}
