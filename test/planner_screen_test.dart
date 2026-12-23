import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_common.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/widgets/qty_stepper.dart';
import 'package:my_app/core/widgets/receipt_card.dart';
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

  testWidgets('plan a dish for a day, see it in week and month, remove it',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const OrarioApp()));
    await _settle(tester);

    // The app starts on "Today"; open the plan tab.
    await tester.tap(find.text(S.planner).last);
    await _settle(tester);

    // Week view is the default and shows the range title; the week is empty.
    expect(find.text('12–18 жовтня 2026'), findsOneWidget);
    expect(find.text(SS2.emptyWeekTitle), findsOneWidget);
    // No dishes: no line about the week.
    expect(find.textContaining('порожн'), findsNothing);
    // An empty week has no dishes, so no receipt either.
    expect(find.byType(ReceiptCard), findsNothing);

    // Switch to the day view (today) and add a dish for breakfast.
    await tester.tap(find.text(S.periodDay));
    await _settle(tester);
    expect(find.textContaining('14 жовтня'), findsOneWidget);
    expect(find.text(S.emptyDay), findsNothing);

    await _tap(tester, find.text(SS2.addBreakfast));
    expect(find.text(S.chooseDish), findsOneWidget);
    // Opened for breakfast: only breakfast-like dishes at first, no soup.
    expect(find.text('Борщ'), findsNothing);
    expect(find.text('Омлет із сиром'), findsOneWidget);
    // All dishes: borscht appears.
    await tester.tap(find.byKey(const ValueKey('picker_filters')));
    await _settle(tester);
    await tester.tap(find.text(S.pickerAll));
    await _settle(tester);
    await tester.tap(find.text('Борщ').last);
    await _settle(tester);
    // Borscht keeps, but it is added as a plain dish: no window, no batch label.
    expect(find.text(S.batchTitle), findsNothing);
    expect(find.textContaining('Готуємо'), findsNothing);

    expect(find.text(S.emptyDay), findsNothing);
    expect(find.text('Борщ'), findsOneWidget);
    expect(find.textContaining(servingsText(1)), findsWidgets);

    // The totals are a collapsed receipt; a tap opens leftovers, calories and
    // the demo marker.
    expect(find.textContaining('· купити '), findsOneWidget);
    expect(find.text(S.leftoverCost), findsNothing);
    await _dismissSnack(tester);
    await _tap(tester, find.textContaining('· купити '));
    expect(find.text(S.leftoverCost), findsOneWidget);
    // Borscht for 1 portion is about 376 kcal.
    expect(find.text(S.calories), findsOneWidget);
    expect(find.text('≈ 376 ккал'), findsOneWidget);
    expect(find.textContaining('демо-ціна'), findsOneWidget);

    // The day still has two empty meals.
    expect(find.text(SS2.emptyMeals(2)), findsOneWidget);
    expect(find.byTooltip(SCommon.increase), findsNothing);

    // Portions are changed in a sheet, opened by a tap on them.
    expect(tester.getSize(find.ancestor(
        of: find.text(servingsText(1)), matching: find.byType(InkWell)).first).height,
        greaterThanOrEqualTo(48));
    await _tap(tester, find.text(servingsText(1)));
    await tester.tap(find.byTooltip(SCommon.increase));
    await _settle(tester);
    expect(find.text('2'), findsOneWidget);
    await tester.tap(find.byTooltip(SCommon.decrease));
    await _settle(tester);
    expect(find.text(servingsText(1)), findsOneWidget);
    await tester.tap(find.byTooltip(SCommon.increase));
    await _settle(tester);
    Navigator.of(tester.element(find.byType(QtyStepper))).pop();
    await _settle(tester);

    // The menu of the dish opens the same sheet.
    await _tap(tester, find.byTooltip(SS2.dishActions));
    await tester.tap(find.text(SS2.portions));
    await _settle(tester);
    expect(find.text('2'), findsOneWidget);
    Navigator.of(tester.element(find.byType(QtyStepper))).pop();
    await _settle(tester);

    // Week view lists the dish on its day; Monday and Tuesday are folded away.
    await _tap(tester, find.text(S.periodWeek));
    expect(find.text('${S.breakfast} · Борщ'), findsOneWidget);
    // Not the usual one portion, so they are named.
    expect(find.text(' · ${servingsText(2)}'), findsOneWidget);
    // From today on: Monday and Tuesday are over.
    expect(find.text(SS2.emptyMeals(14)), findsOneWidget);
    final past = SS2.pastDays('пн, вт');
    expect(find.text(past), findsOneWidget);
    expect(find.text('12'), findsNothing);
    await _tap(tester, find.text(past));
    expect(find.text(past), findsNothing);
    expect(find.text('12'), findsOneWidget);

    // Clearing the week can be taken back with the very same entries.
    List<String> ids() => [for (final e in container.read(mealPlanProvider).value!.entries) e.id];
    final before = ids();
    expect(before, hasLength(1));
    await _tap(tester, find.byTooltip(SS2.more));
    await tester.tap(find.text(SS2.clearWeek));
    await _settle(tester);
    await tester.tap(find.text(SS2.clear));
    await _settle(tester);
    expect(ids(), isEmpty);
    expect(find.text(SS2.weekCleared), findsOneWidget);
    await tester.tap(find.text(SS2.undo));
    await _settle(tester);
    expect(ids(), before);

    // Month view marks the day; tapping it opens the day.
    await _tap(tester, find.text(S.periodMonth));
    expect(find.text('Жовтень 2026'), findsOneWidget);
    expect(find.byKey(const ValueKey('month_dot')), findsOneWidget);

    await _tap(tester, find.text('14'));
    expect(find.textContaining('14 жовтня'), findsOneWidget);

    // Remove the dish from its menu and take it back: the very same entry.
    await _tap(tester, find.byTooltip(SS2.dishActions));
    await tester.tap(find.text(S.removeDish));
    await _settle(tester);
    expect(find.text(S.emptyDay), findsNothing);
    expect(ids(), isEmpty);
    expect(find.text(SS2.dishRemoved), findsOneWidget);
    await tester.tap(find.text(SS2.undo));
    await _settle(tester);
    expect(ids(), before);

    // A swipe removes it too.
    await tester.ensureVisible(find.byType(Dismissible));
    await tester.pump();
    await tester.drag(find.byType(Dismissible), const Offset(-400, 0));
    await _settle(tester);
    expect(ids(), isEmpty);
    expect(find.text(S.emptyDay), findsNothing);
    await tester.tap(find.text(SS2.undo));
    await _settle(tester);
    expect(ids(), before);
  });
}
