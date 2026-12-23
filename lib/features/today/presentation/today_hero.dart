import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s1.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/widgets/widgets.dart';
import '../../planner/data/day_stats_provider.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../recipes/data/seed_repository.dart';

/// The one dark card: what today's dishes cost. Absent on a day without dishes.
class TodayHero extends ConsumerWidget {
  const TodayHero({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final recipes = ref.watch(seedDataProvider).value?.recipesById ?? const {};
    final entries = [
      for (final e in ref.watch(mealPlanProvider).value?.entriesOn(today) ?? const <PlanEntry>[])
        if (recipes.containsKey(e.recipeId)) e,
    ];
    final count = entries.length;
    if (count == 0) return const SizedBox.shrink();

    final summary = ref.watch(periodSummaryForProvider(DateRange.day(today)));
    final cookMinutes = ref.watch(dayStatsProvider(today))?.cookMinutes ?? 0;
    // The sum of the rows below exactly as they are shown.
    final total = summary?.dishCostByDay[today] ?? Money.zero;
    final incomplete = summary?.incompleteDays.contains(today) ?? false;
    final facts = [
      S.dishesCount(count),
      if (cookMinutes > 0) SS1.cooking(formatMinutes(cookMinutes)),
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      child: OCard(
        variant: OCardVariant.hero,
        // The card has its own text colours: read the styles inside it.
        child: Builder(builder: (context) {
          final text = Theme.of(context).textTheme;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(SS1.heroLabel, style: text.labelLarge),
              const SizedBox(height: Gap.xs),
              Align(
                alignment: Alignment.centerLeft,
                child: MoneyText(
                  incomplete && total == Money.zero ? null : total,
                  size: MoneySize.hero,
                  approximate: incomplete,
                ),
              ),
              const SizedBox(height: Gap.md),
              Text(facts, style: text.bodyMedium),
            ],
          );
        }),
      ),
    );
  }
}
