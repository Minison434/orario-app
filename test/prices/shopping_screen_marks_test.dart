import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';

import 'shopping_screen_helpers.dart';

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  testWidgets('legacy mark renders checked and is rewritten to the quantity form', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([
        PlanEntry(date: DateTime.utc(2026, 10, 20), meal: MealType.dinner, recipeId: 'borscht', portions: 2),
      ]),
      // Legacy mark: <range>|<ingredientId>|<dimension>, week of 2026-10-19.
      'shopping_checked_v1': ['20261019-20261025|beet|mass'],
    });

    // Tall view: the list is lazy and the store card sits above the items.
    await pumpApp(tester, DateTime.utc(2026, 10, 19), size: const Size(420, 3600));
    // A bought line sits in the folded block.
    await tester.tap(find.byKey(const ValueKey('bought_block')));
    await settle(tester);
    final beetTile = find.ancestor(
      of: find.text('Буряк'),
      matching: find.byType(CheckboxListTile),
    );
    expect(beetTile, findsOneWidget);
    expect(tester.widget<CheckboxListTile>(beetTile).value, isTrue);

    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getStringList('shopping_checked_v1');
    expect(stored, hasLength(1));
    expect(stored!.single, matches(RegExp(r'^20261019-20261025\|beet-q\d+\|mass$')));
  });
}
