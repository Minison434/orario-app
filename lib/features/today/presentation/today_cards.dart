import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s1.dart';
import '../../../core/l10n/s_s4.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/money/money_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../budget/data/budget_providers.dart';
import '../../budget/domain/budget_plan.dart';

import '../../family/data/family_providers.dart';
import '../../family_group/data/data_scope.dart';
import '../../nutrition/data/nutrition_providers.dart';
import '../../nutrition/presentation/goal_dialog.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/presentation/auto_plan_sheet.dart';
import '../../prices/presentation/price_label.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../recipes/data/seed_repository.dart';
import '../../planner/data/auto_plan_provider.dart';
import '../../recommendations/data/recommendation_providers.dart';
import '../../stores/presentation/location_prompt.dart';

/// Shown instead of the schedule while the whole week has no dishes.
class EmptyWeek extends ConsumerWidget {
  const EmptyWeek({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
        children: [
          const EmptyState(title: SS1.emptyWeekTitle, message: SS1.emptyWeekText),
          // The button is outside the empty state to carry its own key.
          if (ref.watch(canEditPlanProvider))
            FilledButton(
              key: const ValueKey('teaser_auto_plan'),
              onPressed: () {
                // The sheet plans the week of the planner's date: make it today.
                ref.read(plannerViewProvider.notifier).goToToday();
                showAutoPlanSheet(context);
              },
              child: const Text(SS1.planWeek),
            ),
        ],
      );
}

/// A quiet row that leads somewhere: no card, no frame.
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.onTap, required this.child, this.trailing});

  final VoidCallback onTap;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    final row = InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(Radii.card),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                child: DefaultTextStyle.merge(
                  style: Theme.of(context).textTheme.bodyLarge,
                  child: child,
                ),
              ),
            ),
            const SizedBox(width: Gap.sm),
            Icon(Icons.chevron_right_rounded, color: color),
          ],
        ),
      ),
    );
    final extra = trailing;
    return extra == null ? row : Row(children: [Expanded(child: row), extra]);
  }
}

String _whole(Money m) => formatUah(m, withKopecks: false, withCurrency: false);

/// A line that says in words, under itself, by how much a limit is passed.
class _LimitLine extends StatelessWidget {
  const _LimitLine({required this.line, required this.over, required this.onTap});

  final String line;

  /// Null while within the limit.
  final String? over;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final note = over;
    return _LinkRow(
      onTap: onTap,
      child: note == null
          ? Text(line)
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(line),
                Text(
                  note,
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.tertiary),
                ),
              ],
            ),
    );
  }
}

/// Calories of the day against the goal; absent when nothing is counted.
class CaloriesRow extends ConsumerWidget {
  const CaloriesRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final kcal = ref.watch(periodNutritionForProvider(DateRange.day(today)))?.totalKcal ?? 0;
    if (kcal <= 0) return const SizedBox.shrink();
    final goal = autoPlanDailyKcal(
      members: ref.watch(familySummaryProvider).members,
      personalGoal: ref.watch(effectiveCalorieGoalProvider),
      factor: ref.watch(foodPreferencesValueProvider).goal.kcalFactor,
    );
    // Whole kilocalories, grouped like money (the same separator).
    String grouped(int n) => _whole(Money(n * 100));
    return _LimitLine(
      line: SS1.caloriesOf(grouped(kcal), grouped(goal)),
      over: kcal > goal ? SS1.kcalOver(grouped(kcal - goal)) : null,
      onTap: () {
        // Without a family the goal is the person's own, edited right here.
        if (ref.read(familySummaryProvider).isEmpty) {
          editCalorieGoal(context, ref);
        } else {
          context.push('/family');
        }
      },
    );
  }
}

/// What the week costs against the budget.
class WeekRow extends ConsumerWidget {
  const WeekRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final summary = ref.watch(periodSummaryForProvider(DateRange.week(today)));
    final spent = summary?.purchaseTotal ?? Money.zero;
    final missing = summary?.hasMissingPrices ?? false;
    final setting = ref.watch(budgetProvider).value;
    final limit = setting == null ? null : deriveBudgets(setting, DateRange.week(today).start).week;
    void openBudget() => context.push('/budget');
    if (limit == null || limit.kopecks <= 0) {
      return _LimitLine(line: SS1.setBudget, over: null, onTap: openBudget);
    }
    if (missing && spent == Money.zero) {
      return _LimitLine(line: SS1.weekUnknown(_whole(limit)), over: null, onTap: openBudget);
    }
    return _LimitLine(
      line: SS1.weekOf(missing ? SS4.atLeast(_whole(spent)) : _whole(spent), _whole(limit)),
      over: spent.kopecks > limit.kopecks ? SS1.budgetOver(_whole(spent - limit)) : null,
      onTap: openBudget,
    );
  }
}

/// Dishes that fit the leftovers of the current week.
class LeftoverRow extends ConsumerWidget {
  const LeftoverRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final n = ref.watch(recommendationsProvider).take(maxLeftoverSuggestions).length;
    if (n == 0) return const SizedBox.shrink();
    return _LinkRow(
      onTap: () => context.go('/shopping'),
      child: Text(S.leftoverTeaser(n)),
    );
  }
}

/// Asks for the place once, without a dialog over the screen.
class AddressRow extends ConsumerWidget {
  const AddressRow({super.key});

  Future<void> _later(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(locationCardProvider.notifier).later();
    } catch (_) {
      messenger.showSnackBar(const SnackBar(content: Text(SS1.saveFailed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(locationCardProvider).value != true) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: Gap.xl),
      child: _LinkRow(
        onTap: () => context.push('/location'),
        trailing: IconButton(
          tooltip: SS1.later,
          icon: const Icon(Icons.close_rounded),
          onPressed: () => _later(context, ref),
        ),
        child: const Text(SS1.addressRow),
      ),
    );
  }
}

/// Where the prices come from: once, at the very bottom.
class PriceNote extends ConsumerWidget {
  const PriceNote({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final hasDishes = ref.watch(mealPlanProvider).value?.entriesOn(today).isNotEmpty ?? false;
    final summary = ref.watch(periodSummaryForProvider(
      hasDishes ? DateRange.day(today) : DateRange.week(today),
    ));
    final date = summary?.oldestObservedAt;
    if (summary == null || date == null) return const SizedBox.shrink();
    final label = priceLabelFrom(
      sources: summary.sourceRefs,
      date: date,
      approximate: ref.watch(pricesApproximateProvider),
      today: today,
    );
    if (label.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Gap.x2),
      child: Text(
        label,
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}
