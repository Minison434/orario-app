import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s1.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('empty Today invites to build the week and opens the sheet', (tester) async {
    SharedPreferences.setMockInitialValues({});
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

    expect(find.text(SS1.emptyWeekText), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('teaser_auto_plan')));
    await _settle(tester);

    // The sheet for the week of today: Wednesday to Sunday, three meals a day.
    expect(find.textContaining('ккал на день з '), findsOneWidget);
  });
}
