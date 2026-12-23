import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/strings.dart';
import '../../family_group/data/data_scope.dart';
import 'shown_sum.dart';
import '../../../core/ui/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../family/data/family_providers.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../preferences/domain/food_preferences.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/presentation/recipe_visual.dart';
import '../data/planner_providers.dart';
import '../domain/copy_week.dart';
import '../domain/meal_plan.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/domain/storage.dart';
import '../domain/batch_plan.dart';
import 'batch_sheet.dart';
import 'copy_day_sheet.dart';
import 'date_labels.dart';
import 'plan_actions.dart';
import 'recipe_picker.dart';

/// One day: meals in order, each with its dishes and a way to add one.
class DayView extends ConsumerWidget {
  const DayView({super.key, required this.day});

  final DateTime day;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(mealPlanProvider).value;
    final entries = plan?.entriesOn(day) ?? const <PlanEntry>[];
    final canEdit = ref.watch(canEditPlanProvider);
    final family = ref.watch(familySummaryProvider);
    final recipesById = ref.watch(seedDataProvider).value?.recipesById;
    // Portions for one dish follow the dish group of the portion profile.
    int portionsFor(PlanEntry e) =>
        family.defaultPortionsFor(recipesById?[e.recipeId]?.portionGroup);
    bool differs(PlanEntry e) =>
        e.batchId == null && e.portions != portionsFor(e).clamp(1, 99);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.end,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Gap.sm,
          children: [
            if (entries.isNotEmpty && canEdit)
              TextButton.icon(
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                icon: const Icon(Icons.copy_all_rounded),
                label: const Text(S.copyDay),
                onPressed: () => showCopyDaySheet(context, ref, day),
              ),
          ],
        ),
        if (entries.isEmpty && !canEdit)
          const Padding(
            padding: EdgeInsets.only(top: Gap.sm),
            child: Text(S.emptyDay),
          ),
        // After the family changed: one tap sets the portions of the day for everybody.
        if (canEdit && !family.isEmpty && entries.any(differs))
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
              icon: const Icon(Icons.family_restroom_rounded),
              label: const Text(S.adjustPortions),
              onPressed: () => _adjustPortions(
                  context, ref, entries.where(differs).toList(), portionsFor),
            ),
          ),
        const SizedBox(height: Gap.sm),
        MealSections(day: day, padding: EdgeInsets.zero),
      ],
    );
  }

  /// Sets the portions of the day and offers to take it back. [applyPlanChange]
  /// does not fit: its undo cannot put back entries that keep their ids.
  Future<void> _adjustPortions(
    BuildContext context,
    WidgetRef ref,
    List<PlanEntry> originals,
    int Function(PlanEntry) portionsFor,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(mealPlanProvider.notifier);
    if (!await guardPlanSave(
        messenger, () => notifier.adjustDayPortions(day, portionsFor))) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: const Text(SS2.portionsAdjusted),
        persist: false,
        duration: const Duration(seconds: 6),
        action: SnackBarAction(
          label: SS2.undo,
          onPressed: () async {
            if (await guardPlanSave(messenger, () => notifier.removeEntries(originals))) {
              await guardPlanSave(messenger, () => notifier.addAll(originals));
            }
          },
        ),
      ));
  }
}

/// The meals of a day on a rail, each with its dishes and a way to add one.
/// Used by the day view and the "Today" screen.
class MealSections extends ConsumerWidget {
  const MealSections({
    super.key,
    required this.day,
    this.padding = const EdgeInsets.symmetric(horizontal: Gap.lg),
  });

  final DateTime day;

  /// The planner has its own screen padding and passes zero.
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final entries = ref.watch(mealPlanProvider).value?.entriesOn(day) ??
        const <PlanEntry>[];
    final prefs = ref.watch(foodPreferencesValueProvider);
    // With untouched settings all four meals show, as before. Once the person chose their
    // meals, the others hide, unless a dish is already planned there.
    bool shown(MealType m) =>
        prefs == FoodPreferences.defaults || prefs.meals.contains(m) || entries.any((e) => e.meal == m);
    final current = dateOnly(day) == ref.watch(todayProvider)
        ? _mealAt(ref.watch(clockProvider)().hour)
        : null;

    DayRailItem item(MealType meal) {
      final dishes = entries.where((e) => e.meal == meal).toList();
      // No rail label: the section draws its own header with the "+" button.
      return DayRailItem(
        node: meal == current
            ? DayNode.now
            : dishes.isEmpty
                ? DayNode.empty
                : DayNode.filled,
        child: _MealSection(
          key: ValueKey(meal),
          day: day,
          meal: meal,
          entries: dishes,
          now: meal == current,
        ),
      );
    }

    return Padding(
      padding: padding,
      child: DayRail(
        items: [
          for (final meal in MealType.values)
            if (shown(meal)) item(meal),
        ],
      ),
    );
  }

  static MealType _mealAt(int hour) => hour < 11
      ? MealType.breakfast
      : hour < 16
          ? MealType.lunch
          : MealType.dinner;
}

class _MealSection extends ConsumerWidget {
  const _MealSection({
    super.key,
    required this.day,
    required this.meal,
    required this.entries,
    required this.now,
  });

  final DateTime day;
  final MealType meal;
  final List<PlanEntry> entries;

  /// The meal of this hour, today.
  final bool now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final canEdit = ref.watch(canEditPlanProvider);
    final theme = Theme.of(context);
    final name = mealLabel(meal);
    final color = now ? theme.colorScheme.primary : theme.colorScheme.onSurfaceVariant;
    final weight = now ? FontWeight.w800 : null;
    String? spoken(String text) => now ? '$text, ${SCommon.now}' : null;
    final addText = switch (meal) {
      MealType.breakfast => SS2.addBreakfast,
      MealType.lunch => SS2.addLunch,
      MealType.dinner => SS2.addDinner,
      MealType.snack => SS2.addSnack,
    };

    final Widget header;
    if (entries.isEmpty && canEdit) {
      header = Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          style: TextButton.styleFrom(
            minimumSize: const Size(48, 48),
            padding: const EdgeInsets.only(right: Gap.md),
            foregroundColor: color,
          ),
          icon: const Icon(Icons.add_rounded),
          label: Text(addText, semanticsLabel: spoken(addText)),
          onPressed: () => _add(context, ref),
        ),
      );
    } else {
      // As high as the button, so the rail node stays level with the name.
      header = ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Gap.minTouch),
        child: Row(
          children: [
            Expanded(
              child: Text(
                name,
                semanticsLabel: spoken(name),
                style: theme.textTheme.labelMedium?.copyWith(color: color, fontWeight: weight),
              ),
            ),
            if (canEdit)
              IconButton(
                tooltip: addText,
                constraints:
                    const BoxConstraints(minWidth: Gap.minTouch, minHeight: Gap.minTouch),
                icon: const Icon(Icons.add_rounded),
                onPressed: () => _add(context, ref),
              ),
          ],
        ),
      );
    }

    // Dishes appear softly and the section grows or shrinks smoothly.
    return SoftSize(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          header,
          for (final entry in entries)
            FadeIn(
              key: ValueKey('card_${entry.id}'),
              child: Padding(
                padding: const EdgeInsets.only(bottom: Gap.sm),
                child: _DishCard(entry: entry),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final recipe = await pickRecipe(context, meal: meal);
    if (recipe == null || !context.mounted) return;
    // Always added as a plain dish; cooking it for several days is
    // a separate, optional button on the dish card.
    final entry = PlanEntry(
      date: day,
      meal: meal,
      recipeId: recipe.id,
      portions: ref.read(familySummaryProvider).defaultPortionsFor(recipe.portionGroup),
    );
    await applyPlanChange(context, ref, WeekChange(added: [entry]), message: SS2.dishAdded);
  }
}

enum _DishAction { portions, batch, copyDay, remove }

class _DishCard extends ConsumerWidget {
  const _DishCard({required this.entry});

  final PlanEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final data = ref.watch(seedDataProvider).value;
    final recipe = data?.recipesById[entry.recipeId];
    if (recipe == null) return const SizedBox.shrink();
    final calc = ref.watch(costCalculatorProvider);
    final city = ref.watch(selectedCityProvider);
    final cost =
        calc?.dishCost(recipe, portions: entry.portions, cityId: city.id);
    final plan = ref.watch(mealPlanProvider).value;
    final batch = plan == null ? null : batchInfoOf(plan, entry, recipe);

    final canEdit = ref.watch(canEditPlanProvider);
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;

    final card = OCard(
      padding: const EdgeInsets.all(Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RecipePicture(recipe: recipe, size: 56),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      recipe.title,
                      style: text.titleMedium,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (batch != null) _BatchLabel(info: batch, recipe: recipe),
                    _PortionsLine(entry: entry, cost: cost == null ? null : shownSum(cost.totalUsed, incomplete: !cost.isComplete), canEdit: canEdit),
                  ],
                ),
              ),
              if (canEdit)
                PopupMenuButton<_DishAction>(
                  icon: const Icon(Icons.more_vert_rounded),
                  tooltip: SS2.dishActions,
                  onSelected: (action) => switch (action) {
                    _DishAction.portions => _showPortions(context, entry),
                    _DishAction.batch => _batch(context, ref, recipe),
                    _DishAction.copyDay => showCopyDaySheet(context, ref, entry.date),
                    _DishAction.remove => _remove(context, ref),
                  },
                  itemBuilder: (_) => [
                    const PopupMenuItem(value: _DishAction.portions, child: Text(SS2.portions)),
                    // Only for dishes that keep, and only while it is a plain dish.
                    if (recipe.storage != null && entry.batchId == null)
                      const PopupMenuItem(value: _DishAction.batch, child: Text(S.batchMake)),
                    const PopupMenuItem(value: _DishAction.copyDay, child: Text(S.copyDay)),
                    const PopupMenuItem(value: _DishAction.remove, child: Text(S.removeDish)),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
    if (!canEdit) return card;

    Widget background(AlignmentGeometry alignment) => Container(
          alignment: alignment,
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
          decoration: BoxDecoration(
            color: scheme.errorContainer,
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: Icon(Icons.delete_rounded, color: scheme.onErrorContainer),
        );

    return Dismissible(
      key: ValueKey(entry.id),
      background: background(Alignment.centerLeft),
      secondaryBackground: background(Alignment.centerRight),
      // The plan removes the card itself: a dismissed widget that stays in the
      // tree (a failed save) is an error.
      confirmDismiss: (_) async {
        _remove(context, ref);
        return false;
      },
      child: card,
    );
  }

  Future<void> _remove(BuildContext context, WidgetRef ref) => applyPlanChange(
        context,
        ref,
        WeekChange(removed: [entry]),
        message: SS2.dishRemoved,
      );

  Future<void> _batch(BuildContext context, WidgetRef ref, Recipe recipe) async {
    final choice = await showBatchSheet(context, recipe: recipe, start: entry.date);
    if (choice == null || choice.days < 2 || !context.mounted) return;
    final id = newBatchId(recipe.id, entry.date, entry.meal);
    await applyPlanChange(
      context,
      ref,
      WeekChange(removed: [entry], added: [
        for (final d in distributeBatch(
            start: entry.date, days: choice.days, portions: choice.portions))
          PlanEntry(
            date: d.date,
            meal: entry.meal,
            recipeId: recipe.id,
            portions: d.portions,
            batchId: id,
          ),
      ]),
      message: SS2.batchPlanned,
    );
  }
}

/// "3 порції · 150,21 грн"; a tap on the portions opens the sheet to change them.
class _PortionsLine extends StatelessWidget {
  const _PortionsLine({required this.entry, required this.cost, required this.canEdit});

  final PlanEntry entry;
  final String? cost;
  final bool canEdit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final style =
        theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final portions = servingsText(entry.portions);
    if (!canEdit) {
      return Text(cost == null ? portions : '$portions · $cost', style: style);
    }
    void open() => _showPortions(context, entry);
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Semantics(
          button: true,
          label: SS2.portionsSpoken(portions),
          excludeSemantics: true,
          onTap: open,
          child: InkWell(
            borderRadius: BorderRadius.circular(Radii.badge),
            onTap: open,
            child: ConstrainedBox(
              constraints:
                  const BoxConstraints(minWidth: Gap.minTouch, minHeight: Gap.minTouch),
              child: Align(
                widthFactor: 1,
                heightFactor: 1,
                alignment: Alignment.centerLeft,
                child: Text(portions, style: style),
              ),
            ),
          ),
        ),
        if (cost != null) Text(' · $cost', style: style),
      ],
    );
  }
}

Future<void> _showPortions(BuildContext context, PlanEntry entry) {
  // A message still on screen lies over this low sheet and takes the taps.
  ScaffoldMessenger.of(context).removeCurrentSnackBar();
  return showOSheet<void>(
    context,
    title: SS2.portions,
    child: _PortionsStepper(entry: entry),
  );
}

class _PortionsStepper extends ConsumerWidget {
  const _PortionsStepper({required this.entry});

  final PlanEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    PlanEntry? find(MealPlan? plan) {
      for (final e in plan?.entriesOn(entry.date) ?? const <PlanEntry>[]) {
        if (e.id == entry.id) return e;
      }
      return null;
    }

    final current = find(ref.watch(mealPlanProvider).value);
    final canEdit = ref.watch(canEditPlanProvider);
    if (current == null) return const SizedBox.shrink();
    return Center(
      child: QtyStepper(
        value: current.portions,
        min: canEdit ? 1 : current.portions,
        max: canEdit ? 99 : current.portions,
        semanticsLabel: SS2.portions,
        onChanged: (v) {
          final latest = find(ref.read(mealPlanProvider).value);
          if (latest == null) return;
          final notifier = ref.read(mealPlanProvider.notifier);
          guardPlanSave(ScaffoldMessenger.of(context), () => notifier.setPortions(latest, v));
        },
      ),
    );
  }
}

/// "Готуємо: 6 порцій на 3 дні" on the cooking day; on the next days
/// "Із заготовки від 19 жовтня, ще 1 день" (red when it is past its time).
class _BatchLabel extends StatelessWidget {
  const _BatchLabel({required this.info, required this.recipe});

  final BatchInfo info;
  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final String line;
    if (info.expired) {
      line = S.batchExpired;
    } else if (info.isCookDay) {
      line = S.batchCookLine(servingsText(info.totalPortions), daysText(info.days));
    } else {
      line = batchFromText(info);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Row(
        children: [
          Icon(Icons.event_repeat_rounded, size: 20, color: info.expired ? scheme.error : scheme.primary),
          const SizedBox(width: Gap.xs),
          Flexible(
            child: Text(
              line,
              style: text.bodySmall?.copyWith(color: info.expired ? scheme.error : scheme.primary),
            ),
          ),
        ],
      ),
    );
  }
}
