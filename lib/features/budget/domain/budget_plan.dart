import '../../../core/money/money.dart';
import '../../planner/domain/meal_plan.dart';

/// The one budget the user typed: [amount] for one kind of [period].
/// The budgets of the other periods are calculated from it.
class BudgetSetting {
  const BudgetSetting({required this.period, required this.amount});

  final PlanPeriod period;
  final Money amount;

  @override
  bool operator ==(Object other) =>
      other is BudgetSetting && other.period == period && other.amount == amount;

  @override
  int get hashCode => Object.hash(period, amount);
}

/// Budgets of the day, the week and the month that contain one date.
class DerivedBudgets {
  const DerivedBudgets({required this.day, required this.week, required this.month});

  final Money day;
  final Money week;
  final Money month;

  Money forPeriod(PlanPeriod p) => switch (p) {
        PlanPeriod.day => day,
        PlanPeriod.week => week,
        PlanPeriod.month => month,
      };
}

int _days(PlanPeriod p, int daysInMonth) => switch (p) {
      PlanPeriod.day => 1,
      PlanPeriod.week => 7,
      PlanPeriod.month => daysInMonth,
    };

/// Day, week and month budgets that follow from [setting], for the month
/// that contains [anchor] (months have 28 to 31 days). The period the user
/// typed keeps exactly the typed amount; the others are rounded to a kopeck.
DerivedBudgets deriveBudgets(BudgetSetting setting, DateTime anchor) {
  final monthDays = DateRange.month(anchor).days;
  final baseDays = _days(setting.period, monthDays);

  Money scale(PlanPeriod target) {
    if (target == setting.period) return setting.amount;
    final days = _days(target, monthDays);
    final k = setting.amount.kopecks;
    return Money((k * days + baseDays ~/ 2) ~/ baseDays);
  }

  return DerivedBudgets(
    day: scale(PlanPeriod.day),
    week: scale(PlanPeriod.week),
    month: scale(PlanPeriod.month),
  );
}
