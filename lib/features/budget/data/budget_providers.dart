import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/money/money.dart';
import '../../family_group/data/data_scope.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../domain/budget_plan.dart';
import '../domain/budget_store.dart';
import 'local_budget_store.dart';

/// Where the budget is stored: on this device, or shared in the family group.
final budgetStoreProvider = Provider<BudgetStore>((ref) => switch (ref.watch(dataScopeProvider)) {
      PersonalScope() => const LocalBudgetStore(),
      GroupScope(:final groupId) => ref.watch(groupDataFactoryProvider)!.budget(groupId),
      WaitingScope() => const BlockedBudgetStore(),
      FailedScope(:final error) => BlockedBudgetStore(error),
    });

/// The budget the user set (one amount for one period), kept durable by the
/// [BudgetStore]. Null means no budget. The other periods are derived, see
/// [derivedBudgetsProvider].
class BudgetNotifier extends AsyncNotifier<BudgetSetting?> {
  @override
  Future<BudgetSetting?> build() {
    final first = Completer<BudgetSetting?>();
    final sub = ref.watch(budgetStoreProvider).watch().listen(
      (setting) {
        if (!first.isCompleted) {
          first.complete(setting);
        } else {
          state = AsyncData(setting); // a change that came from the store
        }
      },
      onError: (Object error, StackTrace stack) {
        if (!first.isCompleted) {
          first.completeError(error, stack);
        } else {
          state = AsyncError(error, stack);
        }
      },
    );
    ref.onDispose(sub.cancel);
    return first.future;
  }

  /// Saves [amount] for [period]. The other periods follow automatically.
  Future<void> set(PlanPeriod period, Money amount) async {
    if (amount.kopecks <= 0) throw ArgumentError('Budget must be positive');
    await ref.read(budgetStoreProvider).save(period, amount);
    state = AsyncData(BudgetSetting(period: period, amount: amount));
  }

  /// Removes the budget (and any old per-period limits).
  Future<void> clear() async {
    await ref.read(budgetStoreProvider).clear();
    state = const AsyncData(null);
  }
}

final AsyncNotifierProvider<BudgetNotifier, BudgetSetting?> budgetProvider =
    AsyncNotifierProvider<BudgetNotifier, BudgetSetting?>(BudgetNotifier.new);

/// Day, week and month budgets of today's periods; null without a budget.
final Provider<DerivedBudgets?> derivedBudgetsProvider = Provider<DerivedBudgets?>((ref) {
  final setting = ref.watch(budgetProvider).value;
  if (setting == null) return null;
  return deriveBudgets(setting, ref.watch(todayProvider));
});

/// How a spend compares with a limit.
class BudgetStatus {
  const BudgetStatus({required this.limit, required this.spent});

  final Money limit;
  final Money spent;

  Money get left => limit - spent;

  bool get isOver => spent.kopecks > limit.kopecks;

  /// Percent of the limit from which a calm heads-up is shown (not yet over).
  static const nearPercent = 80;

  /// [nearPercent] or more of the limit is spent, but not over it. False without a limit.
  bool get isNearLimit =>
      limit.kopecks > 0 && !isOver && spent.kopecks * 100 >= limit.kopecks * nearPercent;

  /// 0.0 to 1.0 for a progress bar (capped at 1).
  double get fraction =>
      limit.kopecks == 0 ? 0 : (spent.kopecks / limit.kopecks).clamp(0.0, 1.0);
}
