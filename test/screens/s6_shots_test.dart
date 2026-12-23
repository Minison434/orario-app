// Screenshots of the shopping screen (task s6).
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';

import 'shot_kit.dart';

const _tall = Size(412, 2000);

/// These dishes are priced in full by all four chains, so they can be compared.
const _complete = ['oatmeal_apple', 'syrnyky', 'pasta_tomato', 'mashed_potatoes', 'lentil_soup'];

const _address =
    '{"lat":50.45,"lon":30.52,"label":"Київ, вул. Хрещатик, 1","source":"address"}';

Map<String, Object> _prefs({
  List<String> recipes = _complete,
  bool address = true,
  String? chain,
}) =>
    {
      'meal_plan_v1': encodePlan([
        for (final (i, id) in recipes.indexed)
          PlanEntry(
            date: DateTime.utc(2026, 10, 14 + i % 5),
            meal: MealType.dinner,
            recipeId: id,
            portions: 3,
          ),
      ]),
      'budget_base_period': 'week',
      'budget_base_kopecks': 100000,
      'shopping_extras_v1': '[{"id":"1","title":"Зубна паста","checked":false}]',
      if (address) 'user_location_v1': _address,
      'selected_chain_v1': ?chain,
    };

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(finder);
  await settleShot(tester);
}

/// Taps and scrolls so that what has opened starts at the top of the picture.
Future<void> _open(WidgetTester tester, Finder toggle, Finder block) async {
  await _tap(tester, toggle);
  await tester.ensureVisible(block);
  await tester.pump(const Duration(milliseconds: 500));
}

/// Back to the top, so that the picture starts with the title.
Future<void> _toTop(WidgetTester tester) async {
  await tester.drag(find.byType(CustomScrollView).first, const Offset(0, 6000));
  await tester.pump(const Duration(milliseconds: 500));
}

/// One more round of the kit's waiting (it runs again after any prepare): the
/// rows finish fading from disabled to enabled.
Future<void> _again(WidgetTester tester, ProviderContainer _) => settleShot(tester);

void main() {
  screenShot('s6_list', route: '/shopping', size: _tall, prefs: _prefs(), prepare: _again);
  screenShot('s6_first', route: '/shopping', prefs: _prefs(), prepare: _again);

  screenShot('s6_stores_open', route: '/shopping', size: _tall, prefs: _prefs(), prepare: (tester, _) async {
    await _tap(tester, find.byKey(const ValueKey('store_row')));
    await _toTop(tester);
  });

  screenShot('s6_partly_bought', route: '/shopping', size: _tall, prefs: _prefs(), prepare: (tester, _) async {
    for (var i = 0; i < 3; i++) {
      await _tap(tester, find.byType(CheckboxListTile).first);
    }
    await _tap(tester, find.byKey(const ValueKey('bought_block')));
    await _toTop(tester);
  });

  screenShot('s6_all_bought', route: '/shopping', size: _tall, prefs: _prefs(recipes: ['oatmeal_apple']),
      prepare: (tester, _) async {
    // The bought block is folded, so every tile left is still to buy.
    for (var i = 0; i < 20 && find.byType(CheckboxListTile).evaluate().isNotEmpty; i++) {
      await _tap(tester, find.byType(CheckboxListTile).first);
    }
    await _toTop(tester);
  });

  screenShot('s6_empty', route: '/shopping', empty: true, prepare: _again);
  screenShot('s6_no_address',
      route: '/shopping', size: _tall, prefs: _prefs(address: false), prepare: _again);
  screenShot('s6_incomplete',
      route: '/shopping', size: _tall, prefs: _prefs(recipes: ['borscht'], chain: 'fora'), prepare: _again);
  screenShot('s6_large',
      route: '/shopping', textScale: 1.3, size: _tall, prefs: _prefs(), prepare: _again);

  // Fora sells onion with a past promo, so the sheet has all its lines.
  screenShot('s6_details_sheet', route: '/shopping', prefs: _prefs(chain: 'fora'), prepare: (tester, _) async {
    await _tap(tester, find.byKey(const ValueKey('details_onion')));
  });

  screenShot('s6_receipt_open', route: '/shopping', size: _tall, prefs: _prefs(), prepare: (tester, _) async {
    final receipt = find.byType(ReceiptCard);
    await _open(tester, find.descendant(of: receipt, matching: find.byType(InkWell)), receipt);
  });

  // Borscht and the usual dishes need products that are at home by default.
  screenShot('s6_pantry_open', route: '/shopping', size: _tall, prefs: _prefs(recipes: ['borscht', 'syrnyky']),
      prepare: (tester, _) async {
    final toggle = find.byKey(const ValueKey('pantry_block'));
    await _open(tester, toggle, toggle);
  });

  screenShot('s6_pantry_sheet', route: '/shopping', prefs: _prefs(recipes: ['borscht', 'syrnyky']),
      prepare: (tester, _) async {
    await _tap(tester, find.byKey(const ValueKey('pantry_block')));
    await _tap(tester, find.byKey(const ValueKey('pantry_edit')));
  });

  screenShot('s6_leftovers_open', route: '/shopping', size: _tall, prefs: _prefs(), prepare: (tester, _) async {
    final toggle = find.byKey(const ValueKey('leftovers_toggle'));
    await _open(tester, toggle, toggle);
  });
}
