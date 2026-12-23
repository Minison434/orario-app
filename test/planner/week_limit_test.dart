import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/features/budget/domain/budget_plan.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';

void main() {
  // A monthly budget. The week of Feb 2-8 2026 starts in February (28 days),
  // today is Jan 28: the week limit must come from the week's own start.
  final monthly = BudgetSetting(period: PlanPeriod.month, amount: const Money.uah(3100));
  final today = DateTime.utc(2026, 1, 28);
  final nextWeek = DateRange.week(DateTime.utc(2026, 2, 2));

  test('the week limit is taken from the start of the week, not from today', () {
    // Shopping and the plan both use the week's start: 3100 * 7 / 28.
    final fromWeekStart = deriveBudgets(monthly, nextWeek.start).week;
    expect(fromWeekStart, const Money.uah(775));
    expect(deriveBudgets(monthly, nextWeek.start).forPeriod(PlanPeriod.week), fromWeekStart);
    // The old source (today) gives a different number for the same week.
    expect(deriveBudgets(monthly, today).week, isNot(fromWeekStart));
  });
}
