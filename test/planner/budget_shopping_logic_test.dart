import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/money/money_parse.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/features/budget/domain/budget_plan.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:shared_preferences/shared_preferences.dart';

ProviderContainer container() {
  final c = ProviderContainer();
  addTearDown(c.dispose);
  return c;
}

ShoppingItem item(String id) => ShoppingItem(
      ingredientId: id,
      name: id,
      aisle: Aisle.grocery,
      needed: Quantity.of(100, Unit.g),
      issue: ShoppingIssue.none,
    );

void main() {
  group('parseUah', () {
    test('accepts whole and fractional amounts', () {
      expect(parseUah('1500'), const Money.uah(1500));
      expect(parseUah(' 1 500,50 '), const Money(150050));
      expect(parseUah('99.9'), const Money(9990));
      expect(parseUah('0,5'), const Money(50));
      expect(parseUah('12.05'), const Money(1205));
    });

    test('rejects empty, zero, negative, malformed and absurd input', () {
      for (final bad in ['', '  ', '0', '0,00', '-5', 'abc', '12,345', '1e5', '1,2,3', '99999999999']) {
        expect(parseUah(bad), isNull, reason: bad);
      }
      expect(parseUah('1000001'), isNull);
      expect(parseUah('1000000'), const Money.uah(1000000));
    });
  });

  group('derived budgets', () {
    // October 2026 has 31 days, February 2026 has 28.
    final oct = DateTime(2026, 10, 19);
    final feb = DateTime(2026, 2, 10);

    test('a week budget gives the day and the month', () {
      final d = deriveBudgets(
        const BudgetSetting(period: PlanPeriod.week, amount: Money.uah(700)),
        oct,
      );
      expect(d.week, const Money.uah(700)); // exactly what was typed
      expect(d.day, const Money.uah(100));
      expect(d.month, const Money.uah(3100)); // 100 per day, 31 days
    });

    test('a day budget gives the week and the month', () {
      final d = deriveBudgets(
        const BudgetSetting(period: PlanPeriod.day, amount: Money.uah(250)),
        feb,
      );
      expect(d.day, const Money.uah(250));
      expect(d.week, const Money.uah(1750));
      expect(d.month, const Money.uah(7000)); // 28 days
    });

    test('a month budget keeps its amount and rounds the rest to a kopeck', () {
      final d = deriveBudgets(
        const BudgetSetting(period: PlanPeriod.month, amount: Money.uah(3000)),
        oct,
      );
      expect(d.month, const Money.uah(3000));
      expect(d.day, const Money(9677)); // 3000 / 31 = 96,774...
      expect(d.week, const Money(67742)); // 3000 * 7 / 31 = 677,419...
      expect(d.forPeriod(PlanPeriod.day), d.day);
    });

    test('the month follows the length of the month', () {
      const s = BudgetSetting(period: PlanPeriod.week, amount: Money.uah(700));
      expect(deriveBudgets(s, feb).month, const Money.uah(2800));
      expect(deriveBudgets(s, oct).month, const Money.uah(3100));
    });
  });

  group('budget storage', () {
    test('one budget is kept; changing the period replaces it', () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      expect(await c.read(budgetProvider.future), isNull);
      final n = c.read(budgetProvider.notifier);

      await n.set(PlanPeriod.week, const Money.uah(2000));
      expect(c.read(budgetProvider).value,
          const BudgetSetting(period: PlanPeriod.week, amount: Money.uah(2000)));

      await n.set(PlanPeriod.month, const Money.uah(8000));
      expect(c.read(budgetProvider).value,
          const BudgetSetting(period: PlanPeriod.month, amount: Money.uah(8000)));

      await n.clear();
      expect(c.read(budgetProvider).value, isNull);
      expect((await SharedPreferences.getInstance()).getInt('budget_base_kopecks'), isNull);
    });

    test('is restored on the next start', () async {
      SharedPreferences.setMockInitialValues({
        'budget_base_period': 'month',
        'budget_base_kopecks': 600000,
      });
      final c = container();
      expect(await c.read(budgetProvider.future),
          const BudgetSetting(period: PlanPeriod.month, amount: Money.uah(6000)));
    });

    test('old per-period limits become one budget: week first, bad values ignored', () async {
      SharedPreferences.setMockInitialValues({
        'budget_day_kopecks': 30000,
        'budget_week_kopecks': -5,
        'budget_month_kopecks': 900000,
      });
      final c = container();
      // The week is invalid, so the day is taken before the month.
      expect(await c.read(budgetProvider.future),
          const BudgetSetting(period: PlanPeriod.day, amount: Money.uah(300)));

      SharedPreferences.setMockInitialValues({
        'budget_day_kopecks': 30000,
        'budget_week_kopecks': 150000,
      });
      final c2 = container();
      expect(await c2.read(budgetProvider.future),
          const BudgetSetting(period: PlanPeriod.week, amount: Money.uah(1500)));
    });

    test('a non-positive limit is rejected', () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      await c.read(budgetProvider.future);
      expect(() => c.read(budgetProvider.notifier).set(PlanPeriod.day, Money.zero),
          throwsArgumentError);
    });
  });

  group('BudgetStatus', () {
    test('under, exactly at and over the limit', () {
      final under = BudgetStatus(limit: const Money.uah(1000), spent: const Money.uah(460));
      expect(under.isOver, isFalse);
      expect(under.left, const Money.uah(540));
      expect(under.fraction, closeTo(0.46, 1e-9));

      final exact = BudgetStatus(limit: const Money.uah(100), spent: const Money.uah(100));
      expect(exact.isOver, isFalse);
      expect(exact.left, Money.zero);
      expect(exact.fraction, 1.0);

      final over = BudgetStatus(limit: const Money.uah(100), spent: const Money.uah(460));
      expect(over.isOver, isTrue);
      expect(over.left, const Money(-36000));
      expect(over.fraction, 1.0); // capped for the progress bar
    });

    test('the heads-up starts at 80% and stops once the limit is exceeded', () {
      BudgetStatus s(int limit, int spent) =>
          BudgetStatus(limit: Money.uah(limit), spent: Money.uah(spent));

      expect(s(100, 79).isNearLimit, isFalse);
      expect(s(100, 80).isNearLimit, isTrue);
      expect(s(100, 100).isNearLimit, isTrue); // exactly at the limit is not over
      expect(s(100, 101).isNearLimit, isFalse); // over has its own, stronger message
      expect(s(100, 0).isNearLimit, isFalse);
      expect(s(0, 0).isNearLimit, isFalse); // no limit, no heads-up
    });
  });

  group('bought items', () {
    final week1 = DateRange.week(DateTime.utc(2026, 10, 14));
    final week2 = DateRange.week(DateTime.utc(2026, 10, 21));

    test('a line is bought only for its own period', () {
      expect(itemKey(week1, item('beet')), isNot(itemKey(week2, item('beet'))));
      expect(itemKey(week1, item('beet')), isNot(itemKey(week1, item('onion'))));
      expect(itemKey(week1, item('beet')), itemKey(week1, item('beet')));
    });

    test('toggle marks, unmarks and is saved on the device', () async {
      SharedPreferences.setMockInitialValues({});
      final c = container();
      expect(await c.read(checkedItemsProvider.future), isEmpty);
      final n = c.read(checkedItemsProvider.notifier);
      final key = itemKey(week1, item('beet'));

      await n.toggle(key);
      expect(c.read(checkedItemsProvider).value, {key});
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getStringList('shopping_checked_v1'), [key]);

      await n.toggle(key);
      expect(c.read(checkedItemsProvider).value, isEmpty);
    });
  });
}
