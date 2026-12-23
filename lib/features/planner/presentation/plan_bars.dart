import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/s_s4.dart';
import '../../../core/money/money.dart';
import '../../../core/money/money_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../budget/data/budget_providers.dart';
import '../../budget/domain/budget_plan.dart';
import '../../preferences/data/preferences_providers.dart';
import '../data/planner_providers.dart';
import '../domain/meal_plan.dart';
import '../../../core/l10n/s_q1.dart';

/// One short line about the visible period: with a budget set, what the shopping
/// takes of it, and how many meals are still empty. Nothing to say: no line.
class PlanBars extends ConsumerWidget {
  const PlanBars({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(plannerViewProvider);
    final meals = ref.watch(foodPreferencesValueProvider).meals;
    final entries =
        ref.watch(mealPlanProvider).value?.entriesIn(view.range) ?? const <PlanEntry>[];
    final setting = ref.watch(budgetProvider).value;
    final summary = ref.watch(periodSummaryProvider);
    if (entries.isEmpty) return const SizedBox.shrink();
    // Only meals that can still be planned: from today on. A month is too long
    // for that number to say anything.
    var empty = 0;
    if (view.period != PlanPeriod.month) {
      final today = ref.watch(todayProvider);
      final days = {for (final d in view.range.dates) if (!d.isBefore(today)) d};
      final planned = <(DateTime, MealType)>{
        for (final e in entries)
          if (meals.contains(e.meal) && days.contains(e.date)) (e.date, e.meal),
      }.length;
      empty = days.length * meals.length - planned;
    }

    String hryvnias(Money m) =>
        '${formatUah(m, withKopecks: false, withCurrency: false)}\u00a0${SQ1.uah}';

    final spans = <InlineSpan>[];
    final spoken = <String>[];
    void add(String text, {String? said, TextStyle? style}) {
      if (spans.isNotEmpty) spans.add(const TextSpan(text: ' · '));
      spans.add(TextSpan(text: text, style: style));
      spoken.add(_plain(said ?? text));
    }

    // The day has no money part: the purchase sum is in the receipt.
    if (setting != null && summary != null && view.period != PlanPeriod.day) {
      final spent = summary.purchaseTotal;
      final limit = deriveBudgets(setting, view.range.start).forPeriod(view.period);
      final missing = summary.hasMissingPrices;
      // With a missing price the sum is a lower bound: no "within budget" claim.
      final sum = missing
          ? (spent == Money.zero ? SCommon.noPrice : SS4.atLeast(hryvnias(spent)))
          : hryvnias(spent);
      final unknown = missing && spent == Money.zero;
      add(unknown ? sum : SS2.buySum(sum), said: missing ? SS2.buySum(sum) : SS2.buyFor(sum));
      if (spent.kopecks > limit.kopecks) {
        add(
          SS2.overBudget(hryvnias(Money(spent.kopecks - limit.kopecks))),
          style: TextStyle(color: Theme.of(context).colorScheme.tertiary),
        );
      } else if (!missing) {
        add(SS2.withinBudget);
      }
    }
    if (empty > 0) add(SS2.emptyMeals(empty));
    if (spans.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      child: Text.rich(
        TextSpan(children: spans),
        style: Theme.of(context).textTheme.titleSmall,
        semanticsLabel: spoken.join(', '),
      ),
    );
  }

  /// Semantics read normal spaces; only the visible text keeps "грн" with a
  /// non-breaking space.
  static String _plain(String s) => s.replaceAll('\u00a0', ' ');
}
