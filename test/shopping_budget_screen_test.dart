import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s6.dart';
import 'package:my_app/core/l10n/s_s9b.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/money/money_format.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'pantry_v1': '[]',
      'meal_plan_v1': encodePlan([
        PlanEntry(
          date: DateTime.utc(2026, 10, 14),
          meal: MealType.dinner,
          recipeId: 'borscht',
          portions: 2,
        ),
      ]),
    });
  });

  testWidgets('shopping list with packs and a budget', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    // Shopping tab: the week list of the planned borscht.
    await tester.tap(find.text(S.shopping).last);
    await _settle(tester);
    expect(find.textContaining(S.boughtOf(0, 10)), findsOneWidget);
    expect(find.text(S.aisleProduce), findsOneWidget);
    expect(find.text('Буряк'), findsOneWidget);
    // Personal list: nothing says "view only".
    expect(find.text(S.viewOnlyList), findsNothing);
    // 150 g of beet needed (2 of 4 servings), one whole 1 kg pack for 20,00.
    final beet = find.byKey(const ValueKey('item_beet_mass'));
    expect(find.descendant(of: beet, matching: find.text('1 кг')), findsOneWidget);
    expect(find.textContaining('отрібно'), findsNothing);
    expect(find.text('20,00 грн'), findsOneWidget);
    // The rest of the line is in the details sheet behind the price.
    await tester.tap(find.byKey(const ValueKey('details_beet')));
    await _settle(tester);
    expect(find.text('Купити: 1 кг'), findsOneWidget);
    expect(find.text('Потрібно 150 г · залишиться 850 г'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10));
    await _settle(tester);
    expect(find.text('Купити: 1 кг'), findsNothing);

    // Totals: only whole packs are paid for. Without a budget there is no
    // receipt card (its sum would repeat the store total), only the notes
    // about the prices stay on the screen as plain text.
    expect(find.text('460,00 грн'), findsWidgets);
    expect(find.byType(ReceiptCard), findsNothing);
    expect(find.text(SS6.purchase), findsNothing);
    expect(find.text(SS6.budgetLeft), findsNothing);

    // Mark one item as bought.
    await tester.tap(find.byType(CheckboxListTile).first);
    await _settle(tester);
    // The subtitle shows 1 of 10 for the whole list.
    expect(find.textContaining(S.boughtOf(1, 10)), findsOneWidget);
    // The bought line leaves its aisle for the folded block, and can come back.
    expect(find.text('Буряк'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('bought_block')));
    await _settle(tester);
    expect(find.text('Буряк'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('restore_beet')));
    await _settle(tester);
    expect(find.textContaining(S.boughtOf(0, 10)), findsOneWidget);
    expect(find.byKey(const ValueKey('bought_block')), findsNothing);

    // Aisles are dropdowns: tapping the title folds the aisle, again unfolds it.
    expect(find.text('Буряк'), findsOneWidget);
    await tester.tap(find.text(S.aisleProduce));
    await _settle(tester);
    expect(find.text('Буряк'), findsNothing);
    await tester.tap(find.text(S.aisleProduce));
    await _settle(tester);
    expect(find.text('Буряк'), findsOneWidget);

    // Month view shows the note about perishable products.
    await tester.ensureVisible(find.byKey(const ValueKey('shop_period_month')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('shop_period_month')));
    await _settle(tester);
    expect(find.text(S.monthListNote), findsOneWidget);
    await tester.ensureVisible(find.byKey(const ValueKey('shop_period_week')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('shop_period_week')));
    await _settle(tester);

    // Profile tab, then the budget page: no limit yet, set 1000 UAH for the week.
    await tester.tap(find.text(S.profile).last);
    await _settle(tester);
    await tester.ensureVisible(find.text(S.budget));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(S.budget));
    await _settle(tester);
    expect(find.text(S.budgetNotSet), findsOneWidget);
    await tester.tap(find.text(S.setBudget));
    await _settle(tester);

    await tester.enterText(find.byType(TextField), 'abc');
    await tester.tap(find.text(S.save));
    await _settle(tester);
    expect(find.text(S.budgetInvalid), findsOneWidget);

    await tester.enterText(find.byType(TextField), '1000');
    await tester.tap(find.text(S.save));
    await _settle(tester);
    expect(find.text('${S.budgetLeft}: ${Money.uah(540).uahShort}'), findsOneWidget);
    MeterTone tone() {
      final meter = tester.widget<Meter>(find.byType(Meter));
      return Meter.toneFor(meter.value, meter.max);
    }

    expect(tone(), MeterTone.normal); // 46% spent, no heads-up

    // Close to the limit (92%): the meter turns to "near", still not "over".
    await tester.tap(find.text(S.changeBudget));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), '500');
    await tester.tap(find.text(S.save));
    await _settle(tester);
    expect(tone(), MeterTone.near);
    expect(find.text('${S.budgetLeft}: ${Money.uah(40).uahShort}'), findsOneWidget);

    // A small limit shows how much it is exceeded.
    await tester.tap(find.text(S.changeBudget));
    await _settle(tester);
    await tester.enterText(find.byType(TextField), '100');
    await tester.tap(find.text(S.save));
    await _settle(tester);
    expect(find.text(SCommon.overBy(Money.uah(360).uahShort)), findsOneWidget);
    expect(tone(), MeterTone.over);

    // Removing the limit returns to the empty state.
    await tester.tap(find.text(S.changeBudget));
    await _settle(tester);
    await tester.tap(find.text(SS9b.removeBudgetAction));
    await _settle(tester);
    // Removing asks first.
    await tester.tap(
        find.descendant(of: find.byType(AlertDialog), matching: find.text(S.removeBudget)));
    await _settle(tester);
    expect(find.text(S.budgetNotSet), findsOneWidget);
  });
}
