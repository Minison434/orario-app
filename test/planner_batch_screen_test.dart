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

/// The message with "Undo" lies over the bottom of the screen: take it away
/// before tapping something there.
Future<void> _dismissSnack(WidgetTester tester) async {
  tester.state<ScaffoldMessengerState>(find.byType(ScaffoldMessenger)).removeCurrentSnackBar();
  await tester.pump();
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('borscht is a plain dish; cooking it once for three days is an option', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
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

    // Breakfast "add", all dishes, borscht.
    await tester.tap(find.text(SS2.addBreakfast));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('picker_filters')));
    await _settle(tester);
    await tester.tap(find.text(S.pickerAll));
    await _settle(tester);
    await tester.tap(find.text('Борщ').last);
    await _settle(tester);

    // First it is a plain dish: two portions, no batch label.
    expect(find.text(S.batchTitle), findsNothing);
    expect(find.textContaining('Готуємо'), findsNothing);
    await _dismissSnack(tester);
    await tester.tap(find.byTooltip(SS2.dishActions));
    await _settle(tester);
    expect(find.text(S.batchMake), findsOneWidget);
    await tester.tap(find.text(S.batchMake));
    await _settle(tester);

    // The sheet offers the 4 portions of the recipe over its 3 fridge days: 2 + 1 + 1.
    expect(find.text(S.batchTitle), findsOneWidget);
    Finder inSheet(String text) =>
        find.descendant(of: find.byType(BottomSheet), matching: find.text(text));
    expect(inSheet('2 порції'), findsOneWidget);
    expect(inSheet('1 порція'), findsNWidgets(2));
    await tester.tap(find.text(S.batchAdd));
    await _settle(tester);

    // The cooking day says what is cooked and for how long.
    expect(find.text(S.batchCookLine('4 порції', '3 дні')), findsOneWidget);

    // The next day: a portion from the batch with the days that are left.
    await tester.tap(find.byTooltip(S.nextPeriod));
    await _settle(tester);
    expect(find.text('Борщ'), findsOneWidget);
    expect(find.textContaining('Із заготовки від 14 жовтня'), findsOneWidget);
    expect(find.textContaining('ще 1 день'), findsOneWidget);

    // The third day is the last good one.
    await tester.tap(find.byTooltip(S.nextPeriod));
    await _settle(tester);
    expect(find.textContaining(S.batchLastDay), findsOneWidget);

    // The fourth day has nothing planned.
    await tester.tap(find.byTooltip(S.nextPeriod));
    await _settle(tester);
    expect(find.text(S.emptyDay), findsNothing);
  });
}
