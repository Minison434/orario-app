// Pictures of the budget, family, food, portion and place screens.
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s9b.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';

import 'shot_kit.dart';

const _dishes = [
  'borscht',
  'oatmeal_apple',
  'cheese_omelette',
  'buckwheat_mushrooms',
  'chicken_rice_veg',
  'pasta_tomato',
  'syrnyky',
];

/// A plan for this week and four past weeks of different size (today is
/// 14.10.2026).
Map<String, Object> _withHistory({required int budgetUah}) {
  final entries = <PlanEntry>[];
  // Mondays 14.09, 21.09, 28.09, 05.10 and 12.10.
  for (final (week, dinners) in const [2, 7, 4, 5, 7].indexed) {
    for (var day = 0; day < dinners; day++) {
      entries.add(PlanEntry(
        date: DateTime.utc(2026, 9, 14 + 7 * week + day),
        meal: MealType.dinner,
        recipeId: _dishes[(week * 3 + day) % _dishes.length],
        portions: 3,
      ));
    }
  }
  return {
    'meal_plan_v1': encodePlan(entries),
    'budget_base_period': 'week',
    'budget_base_kopecks': budgetUah * 100,
  };
}

void main() {
  // The shot kit does not load the display font; titles would be boxes.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    final bytes = File('assets/fonts/Unbounded-Variable.ttf').readAsBytesSync();
    await (FontLoader('Unbounded')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
  });

  final history = _withHistory(budgetUah: 1000);
  screenShot('s9b_budget', route: '/budget', prefs: history, size: const Size(412, 915));
  screenShot('s9b_budget_open', route: '/budget', prefs: history, size: const Size(412, 1300),
      prepare: (tester, _) async {
    await tester.tap(find.text(SS9b.historyTitle));
    await settleShot(tester);
  });
  screenShot('s9b_budget_empty', route: '/budget', empty: true);
  screenShot('s9b_budget_over',
      route: '/budget', prefs: _withHistory(budgetUah: 300), size: const Size(412, 915));
  screenShot('s9b_budget_scale13',
      route: '/budget', prefs: history, textScale: 1.3, size: const Size(412, 915));
  screenShot('s9b_family',
      route: '/family',
      prefs: {
        'family_v1': encodeFamily([
          FamilyMember.of('a', MemberType.adult, name: 'Олена').copyWith(isSelf: true),
          FamilyMember.of('b', MemberType.adult, name: 'Андрій'),
          FamilyMember.of('c', MemberType.child, name: 'Соломія'),
        ]),
      });
  screenShot('s9b_member', route: '/family', prepare: (tester, _) async {
    await tester.tap(find.text('Олена'));
    await settleShot(tester);
  });
  screenShot('s9b_food', route: '/food', size: const Size(412, 915));
  screenShot('s9b_portion', route: '/portion', size: const Size(412, 915));
  screenShot('s9b_location', route: '/location', empty: true, size: const Size(412, 915));
}
