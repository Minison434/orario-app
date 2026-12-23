import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/strings.dart';
import 'shown_sum.dart';
import '../../../core/widgets/widgets.dart';
import '../../family/data/family_providers.dart';
import '../../family_group/data/data_scope.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../data/planner_providers.dart';
import '../data/week_templates_provider.dart';
import '../domain/copy_week.dart';
import '../domain/meal_plan.dart';
import 'auto_plan_sheet.dart';
import 'date_labels.dart';
import 'plan_actions.dart';
import 'recipe_picker.dart';
import 'week_sheets.dart';

/// The days of a week as cards. Tapping a day opens it in the day view.
class WeekView extends ConsumerStatefulWidget {
  const WeekView({super.key, required this.range});

  final DateRange range;

  @override
  ConsumerState<WeekView> createState() => _WeekViewState();
}

class _WeekViewState extends ConsumerState<WeekView> {
  bool _pastOpen = false;

  @override
  Widget build(BuildContext context) {
    final range = widget.range;
    final plan = ref.watch(mealPlanProvider).value ?? const MealPlan([]);
    final today = ref.watch(todayProvider);
    final meals = ref.watch(foodPreferencesValueProvider).meals;
    final past = [for (final d in range.dates) if (d.isBefore(today)) d];
    final fullyPast = past.length == range.days;

    if (!fullyPast && plan.entriesIn(range).isEmpty) return _empty();

    final collapsed = past.isNotEmpty && !fullyPast && !_pastOpen;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (collapsed) _pastRow(plan, past, meals),
        for (final day in range.dates)
          if (!collapsed || !day.isBefore(today))
            Padding(
              padding: const EdgeInsets.only(bottom: Gap.xl),
              child: _day(plan, day, today, meals),
            ),
      ],
    );
  }

  Widget _empty() {
    final canEdit = ref.watch(canEditPlanProvider);
    final templates = ref.watch(weekTemplatesProvider).value ?? const [];
    return Column(
      children: [
        EmptyState(
          title: SS2.emptyWeekTitle,
          actionLabel: canEdit ? SS2.autoFill : null,
          onAction: canEdit ? () => showAutoPlanSheet(context) : null,
        ),
        if (canEdit && templates.isNotEmpty)
          FilledButton.tonal(
            onPressed: () => showTemplatesSheet(context, ref, widget.range.start),
            child: const Text(SS2.chooseTemplate),
          ),
      ],
    );
  }

  Widget _pastRow(MealPlan plan, List<DateTime> past, List<MealType> meals) {
    final planned = <(DateTime, MealType)>{
      for (final day in past)
        for (final e in plan.entriesOn(day))
          if (meals.contains(e.meal)) (day, e.meal),
    }.length;
    final days = past.map((d) => weekdaysShort[d.weekday - 1].toLowerCase()).join(', ');
    final total = past.length * meals.length;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.xl),
      child: OCard(
        variant: OCardVariant.sunken,
        onTap: () => setState(() => _pastOpen = true),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Gap.x2),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  SS2.pastDays(days),
                  semanticsLabel: SS2.pastDaysSpoken(days, planned, total),
                ),
              ),
              const SizedBox(width: Gap.sm),
              const Icon(Icons.expand_more_rounded),
            ],
          ),
        ),
      ),
    );
  }

  Widget _day(MealPlan plan, DateTime day, DateTime today, List<MealType> meals) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final recipes = ref.watch(seedDataProvider).value?.recipesById ?? const {};
    final summary = ref.watch(periodSummaryProvider);
    final cost = summary?.dishCostByDay[day];
    final canInvite = ref.watch(canEditPlanProvider) && !day.isBefore(today);
    final entries = plan.entriesOn(day);
    final isToday = day == today;
    final header = [
      if (isToday)
        Text(SS2.todayBadge, style: text.labelMedium?.copyWith(color: theme.colorScheme.primary)),
      if (entries.isNotEmpty && cost != null)
        Text(
          shownSum(cost, incomplete: summary?.incompleteDays.contains(day) ?? false),
          style: text.titleSmall,
        ),
    ];

    final card = OCard(
      onTap: () => ref.read(plannerViewProvider.notifier).goToDay(day),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: MediaQuery.textScalerOf(context).scale(36),
            child: Column(
              children: [
                Text('${day.day}', style: text.headlineSmall),
                Text(weekdaysShort[day.weekday - 1].toLowerCase(), style: text.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: Gap.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (header.isNotEmpty)
                  Wrap(
                    spacing: Gap.sm,
                    runSpacing: Gap.xs,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: header,
                  ),
                for (final e in entries)
                  Padding(
                    padding: const EdgeInsets.only(top: Gap.xs),
                    child: _EntryLine(entry: e, recipe: recipes[e.recipeId]),
                  ),
                if (canInvite)
                  Wrap(
                    spacing: Gap.lg,
                    children: [
                      for (final meal in meals)
                        if (!entries.any((e) => e.meal == meal))
                          TextButton(
                            style: TextButton.styleFrom(
                              minimumSize: const Size(48, 48),
                              padding: EdgeInsets.zero,
                              alignment: Alignment.centerLeft,
                            ),
                            onPressed: () => _invite(day, meal),
                            child: Text(SS2.invite(mealLabel(meal))),
                          ),
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
    if (!isToday) return card;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.primary, width: 2),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: card,
    );
  }

  Future<void> _invite(DateTime day, MealType meal) async {
    final recipe = await pickRecipe(context, meal: meal);
    if (recipe == null || !mounted) return;
    final entry = PlanEntry(
      date: day,
      meal: meal,
      recipeId: recipe.id,
      portions: ref.read(familySummaryProvider).defaultPortionsFor(recipe.portionGroup),
    );
    await applyPlanChange(context, ref, WeekChange(added: [entry]), message: SS2.dishAdded);
  }
}

/// "Сніданок · Бутерброд із ковбасою…" in one line. The portions are named only
/// when they differ from the usual ones, and are never cut off.
class _EntryLine extends ConsumerWidget {
  const _EntryLine({required this.entry, required this.recipe});

  final PlanEntry entry;
  final Recipe? recipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usual = ref
        .watch(familySummaryProvider)
        .defaultPortionsFor(recipe?.portionGroup)
        .clamp(1, 99);
    final title = recipe?.title ?? entry.recipeId;
    final portions = servingsText(entry.portions);
    final style = Theme.of(context).textTheme.bodyMedium;
    final line = Text(
      '${mealLabel(entry.meal)} · $title',
      style: style,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    );

    Widget visible = line;
    if (entry.portions != usual) {
      visible = LayoutBuilder(builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: ' · $portions', style: DefaultTextStyle.of(context).style.merge(style)),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout();
        // The title keeps a good part of the line.
        final fits = painter.width <= box.maxWidth * 0.6;
        painter.dispose();
        // Large text on a narrow screen: the portions get a line of their own.
        if (!fits) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [line, Text(portions, style: style)],
          );
        }
        return Row(children: [Flexible(child: line), Text(' · $portions', style: style)]);
      });
    }
    return Semantics(
      label: '${mealLabel(entry.meal)}, $title, $portions',
      excludeSemantics: true,
      child: visible,
    );
  }
}
