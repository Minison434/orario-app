import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s6.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../budget/data/budget_providers.dart';
import '../../budget/domain/budget_plan.dart';

import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/presentation/shown_sum.dart';
import '../../prices/presentation/price_label.dart';
import '../../recipes/data/seed_repository.dart';
import '../data/shopping_period.dart';

/// Totals of the shopping period. The only place of the screen that says how
/// old the prices are.
class ShoppingReceipt extends ConsumerWidget {
  const ShoppingReceipt({super.key, required this.range, required this.period, required this.hasExtras});

  final DateRange range;
  final ShoppingPeriod period;

  /// There are hand-added things still to buy.
  final bool hasExtras;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(periodSummaryForProvider(range));
    if (summary == null) return const SizedBox.shrink();
    // The limit of the week or month is the same as on the plan: from the start of the range.
    final setting = ref.watch(budgetProvider).value;
    final limit = setting == null
        ? null
        : deriveBudgets(setting, range.start).forPeriod(period.planPeriod);
    final purchase = summary.purchaseTotal;

    final notes = [
      if (summary.hasMissingPrices) S.missingPrices,
      if (summary.oldestObservedAt != null)
        priceLabelFrom(
          sources: summary.sourceRefs,
          date: summary.oldestObservedAt,
          approximate: ref.watch(pricesApproximateProvider),
          today: ref.watch(todayProvider),
        ),
      if (hasExtras) SS6.extrasNotCounted,
    ].where((s) => s.isNotEmpty).toList();

    // Without a budget there is no card: the store sum would only repeat
    // itself. The notes about the prices stay visible as plain text.
    if (limit == null) {
      if (notes.isEmpty) return const SizedBox.shrink();
      final quiet = Theme.of(context).textTheme.bodySmall?.copyWith(color: Theme.of(context).colorScheme.onSurfaceVariant);
      return Text(notes.join(' · '), style: quiet);
    }

    // The folded line names its own number: the budget rest.
    final over = purchase.compareTo(limit) > 0;
    final title = over ? SS6.budgetOver : SS6.budgetLeft;
    final rest = (over ? purchase - limit : limit - purchase).uah;
    final total = ReceiptLine(title, shownRest(rest, over: over, incomplete: summary.hasMissingPrices));

    return ReceiptCard(
      title: title,
      collapsible: true,
      initiallyExpanded: false,
      lines: [
        ReceiptLine(SS6.purchase, shownSum(purchase, incomplete: summary.hasMissingPrices, short: false)),
        ReceiptLine(
          switch (period.planPeriod) {
            PlanPeriod.day => SS6.budgetDay,
            PlanPeriod.week => SS6.budgetWeek,
            PlanPeriod.month => SS6.budgetMonth,
          },
          limit.uah,
        ),
      ],
      total: total,
      footnote: notes.isEmpty ? null : notes.join(' · '),
    );
  }
}
