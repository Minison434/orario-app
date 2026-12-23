import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s1.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  test('formatMinutes', () {
    expect(formatMinutes(45), '45 хв');
    expect(formatMinutes(60), '1 год');
    expect(formatMinutes(80), '1 год 20 хв');
    expect(formatMinutes(125), '2 год 5 хв');
  });

  // Single widget test per file: asset loading works in the first test only.
  testWidgets('Today shows the cooking time of the day', (tester) async {
    SharedPreferences.setMockInitialValues({
      // Oatmeal (15 min) twice in one day is cooked once; borscht takes 70 min.
      'meal_plan_v1': '[{"date":"2026-10-14","meal":"breakfast","recipe":"oatmeal_apple","portions":2},'
          '{"date":"2026-10-14","meal":"snack","recipe":"oatmeal_apple","portions":1},'
          '{"date":"2026-10-14","meal":"lunch","recipe":"borscht","portions":4}]',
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

    expect(find.text('${S.dishesCount(3)} · ${SS1.cooking('1 год 25 хв')}'), findsOneWidget);
  });
}
