import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';

/// Period the shopping screen buys for. Independent of the planner view.
enum ShoppingPeriod { today, week, nextWeek, month }

extension ShoppingPeriodPlan on ShoppingPeriod {
  /// Matching planner period, for the title of the range.
  PlanPeriod get planPeriod => switch (this) {
        ShoppingPeriod.today => PlanPeriod.day,
        ShoppingPeriod.week || ShoppingPeriod.nextWeek => PlanPeriod.week,
        ShoppingPeriod.month => PlanPeriod.month,
      };
}

class ShoppingPeriodNotifier extends Notifier<ShoppingPeriod> {
  @override
  ShoppingPeriod build() => ShoppingPeriod.week;

  void select(ShoppingPeriod period) => state = period;
}

final shoppingPeriodProvider =
    NotifierProvider<ShoppingPeriodNotifier, ShoppingPeriod>(
        ShoppingPeriodNotifier.new);

/// Dates the shopping screen buys for, counted from today.
final Provider<DateRange> shoppingRangeProvider = Provider<DateRange>((ref) {
  final today = ref.watch(todayProvider);
  return switch (ref.watch(shoppingPeriodProvider)) {
    ShoppingPeriod.today => DateRange.day(today),
    ShoppingPeriod.week => DateRange.week(today),
    ShoppingPeriod.nextWeek => DateRange.week(
        DateTime.utc(today.year, today.month, today.day + 7)),
    ShoppingPeriod.month => DateRange.forPeriod(PlanPeriod.month, today),
  };
});
