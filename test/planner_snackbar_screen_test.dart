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
  // Long enough for the bottom sheet slide-in animation to finish.
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pump();
  await tester.tap(finder);
  await _settle(tester);
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('the undo snack bar goes away by itself after 6 seconds', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const OrarioApp()));
    await _settle(tester);

    // Open the plan tab, the day view, and add borscht for breakfast.
    await tester.tap(find.text(S.planner).last);
    await _settle(tester);
    await tester.tap(find.text(S.periodDay));
    await _settle(tester);
    await _tap(tester, find.text(SS2.addBreakfast));
    await tester.tap(find.byKey(const ValueKey('picker_filters')));
    await _settle(tester);
    await tester.tap(find.text(S.pickerAll));
    await _settle(tester);
    await tester.tap(find.text('Борщ').last);
    await _settle(tester);

    // The plan change shows the snack bar with the undo action.
    expect(find.text(SS2.undo), findsOneWidget);
    // The dismiss timer starts after the entrance animation: let it finish.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pump(const Duration(milliseconds: 500));

    await tester.pump(const Duration(seconds: 7));
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.byType(SnackBar), findsNothing);
  });
}
