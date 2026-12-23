import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s9b.dart';
import '../../../core/l10n/s_s4.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/money/money_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../family_group/data/data_scope.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/presentation/shown_sum.dart';
import '../../preferences/presentation/save_guard.dart';
import '../../recipes/data/seed_repository.dart';
import '../data/budget_providers.dart';
import '../domain/budget_plan.dart';
import 'budget_dialog.dart';
import 'budget_history.dart';

String _perPeriod(PlanPeriod p) => switch (p) {
      PlanPeriod.day => S.perDayLabel,
      PlanPeriod.week => S.perWeekLabel,
      PlanPeriod.month => S.perMonthLabel,
    };

/// The budget: one big sum and this week against the plan. The other periods
/// and the past weeks are folded.
class BudgetScreen extends ConsumerStatefulWidget {
  const BudgetScreen({super.key});

  @override
  ConsumerState<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetScreenState extends ConsumerState<BudgetScreen> {
  Future<void> _edit(BudgetSetting? setting) async {
    final remove = await showDialog<bool>(
      context: context,
      builder: (dialog) => BudgetDialog(
        initial: setting,
        anchor: ref.read(todayProvider),
        onSave: (value) => trySave(
          dialog,
          () => ref.read(budgetProvider.notifier).set(value.period, value.amount),
        ),
      ),
    );
    if (remove == true && mounted) await _remove();
  }

  Future<void> _remove() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text(SS9b.removeBudgetTitle),
        content: const Text(SS9b.removeBudgetBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: const Text(S.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(dialog).colorScheme.error),
            onPressed: () => Navigator.of(dialog).pop(true),
            child: const Text(S.removeBudget),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    await trySave(context, () => ref.read(budgetProvider.notifier).clear());
  }

  @override
  Widget build(BuildContext context) {
    final budget = ref.watch(budgetProvider);
    final canEdit = ref.watch(canEditBudgetProvider);
    final viewOnly = ref.watch(sharedPlanProvider) && !canEdit;
    final text = Theme.of(context).textTheme;

    final List<Widget> children;
    if (budget.hasValue) {
      final setting = budget.value;
      children = [
        if (viewOnly) ...[
          Text(S.viewOnlyBudget, style: text.bodySmall),
          const SizedBox(height: Gap.xl),
        ],
        if (setting == null)
          EmptyState(
            icon: Icons.account_balance_wallet_rounded,
            title: S.budgetNotSet,
            message: S.budgetAutoNote,
            actionLabel: canEdit ? S.setBudget : null,
            onAction: () => _edit(null),
          )
        else
          ..._content(setting),
      ];
    } else if (budget.hasError) {
      children = [ErrorState(onRetry: () => ref.invalidate(budgetProvider))];
    } else {
      children = const [SkeletonList(count: 3)];
    }

    final setting = budget.value;
    return OPage(
      title: S.budget,
      bottomBar: budget.hasValue && setting != null && canEdit
          ? ActionBar(primaryLabel: S.changeBudget, onPrimary: () => _edit(setting))
          : null,
      children: children,
    );
  }

  List<Widget> _content(BudgetSetting setting) {
    final today = ref.watch(todayProvider);
    final derived = deriveBudgets(setting, today);
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final failed =
        ref.watch(mealPlanProvider).hasError || ref.watch(seedDataProvider).hasError;

    final current = ref.watch(periodSummaryForProvider(DateRange.week(today)));

    final weeks = <BudgetWeek>[];
    var allLoaded = true;
    for (var i = 4; i >= 1; i--) {
      final range = DateRange.week(DateTime.utc(today.year, today.month, today.day - 7 * i));
      final summary = ref.watch(periodSummaryForProvider(range));
      if (summary == null) {
        allLoaded = false;
        continue;
      }
      weeks.add(BudgetWeek(
        start: range.start,
        end: range.end,
        plan: summary.purchaseTotal,
        budget: deriveBudgets(setting, range.start).week,
        incomplete: summary.hasMissingPrices,
      ));
    }

    return [
      MoneyText(setting.amount, size: MoneySize.hero),
      const SizedBox(height: Gap.xs),
      Text(_perPeriod(setting.period), style: text.bodyLarge),
      const SizedBox(height: Gap.xl),
      if (failed)
        Text(SS9b.countFailed, style: text.bodyMedium)
      else if (current == null)
        const Skeleton(height: 72, radius: Radii.card)
      else
        _week(derived.week, current.purchaseTotal, current.hasMissingPrices),
      const SizedBox(height: Gap.xl),
      ExpansionTile(
        key: const PageStorageKey<String>('budget_history'),
        title: Text(SS9b.historyTitle, style: text.titleMedium),
        tilePadding: const EdgeInsets.symmetric(horizontal: Gap.lg),
        childrenPadding: const EdgeInsets.fromLTRB(Gap.lg, Gap.sm, Gap.lg, 0),
        expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
        shape: const Border(),
        collapsedShape: const Border(),
        textColor: theme.colorScheme.onSurface,
        children: [
          if (failed)
            Text(SS9b.countFailed, style: text.bodyMedium)
          else if (!allLoaded)
            const Skeleton(height: 180, radius: Radii.card)
          else
            BudgetHistory(weeks: weeks),
        ],
      ),
    ];
  }

  // "від" (at least) only when the sum is incomplete and something is spent.
  String _spentLabel(Money spent, bool incomplete) {
    final amount = formatUah(spent, withKopecks: false);
    final showAtLeast = incomplete && spent.kopecks > 0;
    return showAtLeast ? SS4.atLeast(amount) : amount;
  }

  Widget _week(Money limit, Money spent, bool incomplete) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final status = BudgetStatus(limit: limit, spent: spent);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Above the limit the meter itself says by how much.
        Meter(
          title: SS9b.thisWeek,
          value: spent.kopecks,
          max: limit.kopecks,
          label: SS9b.planned(_spentLabel(spent, incomplete)),
          overLabel: (over) => SCommon.overBy(Money(over.round()).uahShort),
        ),
        if (!status.isOver) ...[
          const SizedBox(height: Gap.xs),
          Text(
            '${S.budgetLeft}: ${shownRest(status.left.uahShort, over: false, incomplete: incomplete)}',
            style: text.titleSmall,
          ),
        ],
        if (incomplete) ...[
          const SizedBox(height: Gap.xs),
          Text(
            SS9b.missingPrices,
            style: text.bodySmall!.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}
