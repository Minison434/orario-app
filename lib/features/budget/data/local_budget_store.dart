import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/money/money.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../planner/domain/meal_plan.dart';
import '../domain/budget_plan.dart';
import '../domain/budget_store.dart';

const _basePeriodKey = 'budget_base_period';
const _baseKopecksKey = 'budget_base_kopecks';

/// Old versions kept one limit per period. They are read once when there is
/// no new setting: the week first, then the day, then the month.
String _legacyKey(PlanPeriod p) => 'budget_${p.name}_kopecks';
const _legacyOrder = [PlanPeriod.week, PlanPeriod.day, PlanPeriod.month];

/// The personal budget, saved on the device (shared_preferences).
class LocalBudgetStore implements BudgetStore {
  const LocalBudgetStore();

  /// One event: the saved budget. Nothing else changes it from outside.
  @override
  Stream<BudgetSetting?> watch() => Stream.fromFuture(_load());

  Future<BudgetSetting?> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString(_basePeriodKey);
    final k = prefs.getInt(_baseKopecksKey);
    final period = PlanPeriod.values.where((p) => p.name == name).firstOrNull;
    if (period != null && k != null && k > 0) {
      return BudgetSetting(period: period, amount: Money(k));
    }
    for (final p in _legacyOrder) {
      final legacy = prefs.getInt(_legacyKey(p));
      if (legacy != null && legacy > 0) {
        return BudgetSetting(period: p, amount: Money(legacy));
      }
    }
    return null;
  }

  @override
  Future<void> save(PlanPeriod period, Money amount) async {
    final prefs = await SharedPreferences.getInstance();
    await checkWrite(_basePeriodKey, prefs.setString(_basePeriodKey, period.name));
    await checkWrite(_baseKopecksKey, prefs.setInt(_baseKopecksKey, amount.kopecks));
    for (final p in PlanPeriod.values) {
      await checkWrite(_legacyKey(p), prefs.remove(_legacyKey(p)));
    }
  }

  @override
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await checkWrite(_basePeriodKey, prefs.remove(_basePeriodKey));
    await checkWrite(_baseKopecksKey, prefs.remove(_baseKopecksKey));
    for (final p in PlanPeriod.values) {
      await checkWrite(_legacyKey(p), prefs.remove(_legacyKey(p)));
    }
  }
}
