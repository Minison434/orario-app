import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('dish picker hides dishes by food settings and can show all', (tester) async {
    SharedPreferences.setMockInitialValues({
      'food_prefs_v1': '{"allergens":["lactose","gluten","eggs"]}',
    });
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    await tester.tap(find.text(S.planner).last);
    await _settle(tester);
    await tester.tap(find.text(S.periodDay));
    await _settle(tester);
    await tester.tap(find.text(SS2.addBreakfast));
    await _settle(tester);

    // Many dishes contain milk, gluten or eggs, so some are hidden.
    expect(find.text(S.chooseDish), findsOneWidget);
    expect(find.textContaining('Сховано: '), findsOneWidget);
    expect(find.textContaining('Ймовірно містить'), findsNothing);

    await tester.tap(find.byKey(const ValueKey('toggle_hidden')));
    await _settle(tester);
    expect(find.text(SS2.hiddenShowingAll), findsOneWidget);
  });
}
