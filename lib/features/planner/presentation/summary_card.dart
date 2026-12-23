import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../nutrition/data/nutrition_providers.dart';
import '../../prices/presentation/price_label.dart';
import '../../recipes/data/seed_repository.dart';
import '../data/planner_providers.dart';
import '../domain/meal_plan.dart';
import 'shown_sum.dart';

/// The totals of the visible period as a receipt: collapsed it shows what the
/// dishes cost and what to buy, a tap opens leftovers, calories and price notes.
class SummaryCard extends ConsumerWidget {
  const SummaryCard({
    super.key,
    this.showCalories = false,
    this.purchaseInTitle = true,
    this.range,
    this.margin = const EdgeInsets.fromLTRB(16, 8, 16, 8),
  });

  /// Adds the calories of the period (and the daily average) to the details.
  final bool showCalories;

  /// False when the screen already shows the purchase total above the receipt.
  final bool purchaseInTitle;

  /// Period to total; null means the period shown in the planner.
  final DateRange? range;

  final EdgeInsetsGeometry margin;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final range = this.range;
    final summary = range == null
        ? ref.watch(periodSummaryProvider)
        : ref.watch(periodSummaryForProvider(range));
    final nutrition = range == null
        ? ref.watch(periodNutritionProvider)
        : ref.watch(periodNutritionForProvider(range));
    if (summary == null) return const SizedBox.shrink();
    String dishSum({bool short = true}) => shownSum(
          summary.dishCostTotal,
          incomplete: summary.incompleteDays.isNotEmpty,
          short: short,
        );
    String purchaseSum({bool short = true}) => shownSum(
          summary.purchaseTotal,
          incomplete: summary.hasMissingPrices,
          short: short,
        );
    // Notes under the totals; the source caption is empty for real prices.
    final notes = [
      if (summary.hasMissingPrices) S.missingPrices,
      if (summary.oldestObservedAt != null)
        priceLabelFrom(
          sources: summary.sourceRefs,
          date: summary.oldestObservedAt,
          approximate: ref.watch(pricesApproximateProvider),
        ),
    ].where((s) => s.isNotEmpty).toList();

    return Padding(
      padding: margin,
      child: ReceiptCard(
        collapsible: true,
        initiallyExpanded: false,
        title: purchaseInTitle
            ? SS2.receiptTitle(dishSum(), purchaseSum())
            : SS2.dishesTitle(dishSum()),
        lines: [
          ReceiptLine(SS2.dishes, dishSum(short: false)),
          ReceiptLine(S.purchaseCost, purchaseSum(short: false)),
          ReceiptLine(S.leftoverCost, summary.leftoverValue.uah),
          if (showCalories && nutrition != null) ...[
            ReceiptLine(S.calories, S.kcalApprox(nutrition.totalKcal)),
            if (nutrition.daysWithDishes > 1)
              ReceiptLine(S.kcalAverage, S.kcalApprox(nutrition.averagePerPlannedDay)),
          ],
        ],
        footnote: notes.isEmpty ? null : notes.join(' · '),
      ),
    );
  }
}
