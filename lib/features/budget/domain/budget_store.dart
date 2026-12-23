import '../../../core/money/money.dart';
import '../../planner/domain/meal_plan.dart';
import 'budget_plan.dart';

/// Where the budget lives: on this device, or shared in a family group.
abstract class BudgetStore {
  /// The budget now (null: none), then again whenever it changes elsewhere.
  Stream<BudgetSetting?> watch();

  /// Saves [amount] for [period]; the other periods are derived from it.
  Future<void> save(PlanPeriod period, Money amount);

  /// Removes the budget.
  Future<void> clear();
}
