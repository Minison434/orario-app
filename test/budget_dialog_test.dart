import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s9b.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/money/money_format.dart';
import 'package:my_app/core/money/money_parse.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/budget/presentation/budget_history.dart';
import 'package:my_app/features/budget/presentation/budget_screen.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
import 'package:my_app/features/budget/domain/budget_plan.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> open(WidgetTester tester) async {
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(home: BudgetScreen()),
  ));
  await tester.pump();
  await tester.pump();
  return container;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Keep first: asset loading in the fake async zone works in the first test only.
  testWidgets('budget is saved from the keyboard check key and from the Save button', (tester) async {
    final c = await open(tester);

    // 1. Type, choose "month", press the keyboard "done" key (the blue check).
    await tester.tap(find.text(S.setBudget));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), '10000');
    await tester.tap(find.text(S.periodMonth));
    await tester.pump();
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('10\u00A0000 грн'), findsOneWidget);
    expect(find.text(S.perMonthLabel), findsOneWidget);
    expect(c.read(budgetProvider).value?.period, PlanPeriod.month);
    expect((await SharedPreferences.getInstance()).getInt('budget_base_kopecks'), 1000000);

    // 2. Change it with the Save button, to another period.
    await tester.tap(find.text(S.changeBudget));
    await tester.pump(const Duration(milliseconds: 400));
    // The prefilled amount is grouped and is accepted as it is.
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, '10\u00A0000');
    expect(parseUah(field.controller!.text), const Money.uah(10000));
    await tester.enterText(find.byType(TextField), '700');
    await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text(S.periodDay)));
    await tester.pump();
    await tester.tap(find.text(S.save));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('700 грн'), findsOneWidget);
    expect(find.text(S.perDayLabel), findsOneWidget);

    // 3. A sum typed with a space between thousands and a comma.
    await tester.tap(find.text(S.changeBudget));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byType(TextField), '1 500,50');
    await tester.tap(find.text(S.save));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.read(budgetProvider).value?.amount, const Money(150050));

    // 4. Removing is inside the change dialog and asks first.
    expect(find.text(SS9b.removeBudgetAction), findsNothing);
    await tester.tap(find.text(S.changeBudget));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.ensureVisible(find.text(SS9b.removeBudgetAction));
    await tester.tap(find.text(SS9b.removeBudgetAction));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(SS9b.removeBudgetTitle), findsOneWidget);
    await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: find.text(S.removeBudget)));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pump(const Duration(milliseconds: 400));
    expect(c.read(budgetProvider).value, isNull);
    expect(find.text(S.budgetNotSet), findsOneWidget);
  });

  BudgetWeek week(int day, {required int plan, bool incomplete = false}) => BudgetWeek(
        start: DateTime.utc(2026, 9, day),
        end: DateTime.utc(2026, 9, day + 6),
        plan: Money.uah(plan),
        budget: const Money.uah(1000),
        incomplete: incomplete,
      );

  Future<void> show(WidgetTester tester, Widget child, {double scale = 1}) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.light(),
      home: Scaffold(body: SingleChildScrollView(child: child)),
    ));
  }

  testWidgets('history marks an exceeded week by an icon, text and semantics', (tester) async {
    final semantics = tester.ensureSemantics();
    await show(
      tester,
      BudgetHistory(weeks: [week(7, plan: 800, incomplete: true), week(14, plan: 1200)]),
      scale: 2,
    );
    expect(tester.takeException(), isNull);
    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    // The excess is drawn (bars and icon) and spoken, not written again.
    expect(find.text(SS9b.overBy(Money.uah(200).uahShort)), findsNothing);
    expect(find.text(Money.uah(1200).uahShort), findsOneWidget);
    expect(find.textContaining(SS9b.incomplete), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('з 14.09 по 20.09.*${SS9b.overBy(Money.uah(200).uahShort)}')),
        findsOneWidget);
    semantics.dispose();
  });

  testWidgets('history without a plan says so', (tester) async {
    await show(tester, BudgetHistory(weeks: [week(7, plan: 0), week(14, plan: 0)]));
    expect(find.text(SS9b.historyEmpty), findsOneWidget);
  });

  Future<void> openScreen(
    WidgetTester tester,
    BudgetNotifier Function() notifier, {
    bool canEdit = true,
  }) async {
    final c = ProviderContainer(retry: (_, _) => null, overrides: [
      budgetProvider.overrideWith(notifier),
      canEditBudgetProvider.overrideWithValue(canEdit),
    ]);
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: BudgetScreen()),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('loading shows a skeleton', (tester) async {
    await openScreen(tester, _Loading.new);
    expect(find.byType(SkeletonList), findsOneWidget);
  });

  testWidgets('a read error offers to try again', (tester) async {
    await openScreen(tester, _Broken.new);
    expect(find.text(SCommon.retry), findsOneWidget);
  });

  testWidgets('who cannot edit gets no button on the empty screen', (tester) async {
    await openScreen(tester, _None.new, canEdit: false);
    expect(find.text(S.budgetNotSet), findsOneWidget);
    expect(find.text(S.setBudget), findsNothing);
  });

  testWidgets('empty screen and dialog fit a narrow phone with huge text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await openScreen(tester, _None.new);
    // Not to the very top: the pinned header would cover the button.
    await Scrollable.ensureVisible(tester.element(find.text(S.setBudget)), alignment: 0.5);
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.setBudget));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}

class _Loading extends BudgetNotifier {
  @override
  Future<BudgetSetting?> build() => Future.any([]);
}

class _Broken extends BudgetNotifier {
  @override
  Future<BudgetSetting?> build() async => throw StateError('broken');
}

class _None extends BudgetNotifier {
  @override
  Future<BudgetSetting?> build() async => null;
}
