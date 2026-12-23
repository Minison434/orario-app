import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../budget/data/budget_providers.dart';
import '../../family_group/data/data_scope.dart';
import '../../recipes/data/seed_repository.dart';
import '../data/planner_providers.dart';
import '../domain/copy_week.dart';
import '../domain/meal_plan.dart';
import 'auto_plan_sheet.dart';
import 'date_labels.dart';
import 'day_view.dart';
import 'month_view.dart';
import 'period_header.dart';
import 'plan_actions.dart';
import 'plan_bars.dart';
import 'summary_card.dart';
import 'week_sheets.dart';
import 'week_view.dart';

class PlannerScreen extends ConsumerWidget {
  const PlannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(plannerViewProvider);
    final range = view.range;
    final plan = ref.watch(mealPlanProvider);
    final seed = ref.watch(seedDataProvider);
    final shared = ref.watch(sharedPlanProvider);
    final canEdit = ref.watch(canEditPlanProvider);
    final hasBudget = ref.watch(budgetProvider).value != null;
    final hasDishes = plan.value?.entriesIn(range).isNotEmpty ?? false;
    // The empty current-or-future week shows its own build button, so the app bar hides its copy.
    final emptyWeekButton = view.period == PlanPeriod.week &&
        !hasDishes &&
        !range.end.isBefore(ref.watch(todayProvider)) &&
        plan.hasValue &&
        seed.hasValue;

    final Widget content;
    if (plan.hasError || seed.hasError) {
      content = ErrorState(onRetry: () {
        ref.invalidate(mealPlanProvider);
        ref.invalidate(seedDataProvider);
      });
    } else if (!plan.hasValue || !seed.hasValue) {
      content = const SkeletonList(count: 3);
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const PlanBars(),
          switch (view.period) {
            PlanPeriod.day => DayView(day: range.start),
            PlanPeriod.week => WeekView(key: ValueKey(range.start), range: range),
            PlanPeriod.month => MonthView(range: range),
          },
          // No dishes in the visible period: no receipt.
          if (hasDishes) ...[
            const SizedBox(height: Gap.xl),
            SummaryCard(
              showCalories: true,
              // The day line has no budget part, so the purchase sum goes to the title.
              purchaseInTitle: view.period == PlanPeriod.day || !hasBudget,
              margin: EdgeInsets.zero,
            ),
          ],
        ],
      );
    }

    return OPage.slivers(
      title: S.planTitle,
      subtitle: shared
          ? (canEdit ? S.sharedPlan : '${S.sharedPlan} · ${SS2.viewOnly}')
          : (canEdit ? null : SS2.viewOnly),
      actions: canEdit ? [if (!emptyWeekButton) const _AutoPlanButton(), const _WeekMenu()] : const [],
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const PeriodHeader(),
              const SizedBox(height: Gap.md),
              content,
            ],
          ),
        ),
      ],
    );
  }
}

class _AutoPlanButton extends StatelessWidget {
  const _AutoPlanButton();

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.2,
        // Leaves room for the menu button on a narrow screen with large text.
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.sizeOf(context).width - 2 * Gap.lg - 48 - Gap.sm,
          ),
          child: FilledButton.tonal(
            key: const ValueKey('auto_plan_button'),
            style: FilledButton.styleFrom(
              minimumSize: const Size(48, 48),
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
            ),
            onPressed: () => showAutoPlanSheet(context),
            child: const FittedBox(fit: BoxFit.scaleDown, child: Text(S.autoPlanTitle)),
          ),
        ),
      );
}

enum _WeekAction { copy, save, templates, clear }

/// What "clear the week" removes: from today to Sunday when the week has
/// today (the past stays), the whole week otherwise.
DateRange clearSpan(DateTime anchor, DateTime today) {
  final week = DateRange.week(anchor);
  return week.contains(today) ? DateRange(today, week.end) : week;
}

class _WeekMenu extends ConsumerWidget {
  const _WeekMenu();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final anchor = ref.watch(plannerViewProvider).anchor;
    final clearRange = clearSpan(anchor, ref.watch(todayProvider));
    final entries = ref.watch(mealPlanProvider).value?.entriesIn(clearRange) ?? const <PlanEntry>[];

    return PopupMenuButton<_WeekAction>(
      icon: const Icon(Icons.more_horiz_rounded),
      tooltip: SS2.more,
      onSelected: (action) => switch (action) {
        _WeekAction.copy => showCopyWeekSheet(context, ref, anchor),
        _WeekAction.save => showSaveTemplateDialog(context, ref, anchor),
        _WeekAction.templates => showTemplatesSheet(context, ref, anchor),
        _WeekAction.clear => _clearWeek(context, ref, clearRange),
      },
      itemBuilder: (_) => [
        const PopupMenuItem(value: _WeekAction.copy, child: Text(SS2.copyWeek)),
        const PopupMenuItem(value: _WeekAction.save, child: Text(SS2.saveTemplate)),
        const PopupMenuItem(value: _WeekAction.templates, child: Text(SS2.templates)),
        PopupMenuItem(
          value: _WeekAction.clear,
          enabled: entries.isNotEmpty,
          child: const Text(SS2.clearWeek),
        ),
      ],
    );
  }

  Future<void> _clearWeek(BuildContext context, WidgetRef ref, DateRange range) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text(SS2.clearWeekTitle),
        content: Text(SS2.clearWeekDates(rangeTitle(
          range.start == range.end ? PlanPeriod.day : PlanPeriod.week,
          range,
        ))),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text(S.cancel),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Theme.of(dialog).colorScheme.error),
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text(SS2.clear),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    final plan = ref.read(mealPlanProvider).value;
    if (plan == null) return;
    await applyPlanChange(
      context,
      ref,
      WeekChange(removed: plan.entriesIn(range)),
      message: SS2.weekCleared,
    );
  }
}
