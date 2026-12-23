import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_plan_add.dart';
import '../../../core/l10n/s_s4.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../family/data/family_providers.dart';
import '../../family_group/data/data_scope.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../preferences/domain/food_preferences.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../data/planner_providers.dart';
import '../domain/meal_plan.dart';
import '../domain/meal_suitability.dart';
import '../domain/shareable_recipe.dart';
import 'date_labels.dart';

class AddToPlanSheet extends ConsumerStatefulWidget {
  const AddToPlanSheet({super.key, required this.recipeId, this.initialPortions});

  final String recipeId;

  /// The count shown at first, for example the one of the recipe page; the
  /// default portions when null.
  final int? initialPortions;

  @override
  ConsumerState<AddToPlanSheet> createState() => _AddToPlanSheetState();
}

class _AddToPlanSheetState extends ConsumerState<AddToPlanSheet> {
  static const _dayCount = 14;
  static const _minPortions = 1;
  static const _maxPortions = 99;

  /// Null until the person taps a day: then today is shown as selected.
  DateTime? _day;

  /// Null until the person taps a meal: then the default meal is used.
  MealType? _meal;

  /// Null until the person changes the count: then the default portions are used.
  int? _portions;

  bool _saving = false;
  bool _failed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = dateOnly(ref.watch(todayProvider));
    final day = _day ?? today;

    final planAsync = ref.watch(mealPlanProvider);
    final entriesOnDay = planAsync.value?.entriesOn(day) ?? const <PlanEntry>[];
    final seed = ref.watch(seedDataProvider).value;
    final recipe = seed?.recipesById[widget.recipeId];
    final missing = seed != null && recipe == null;

    // The same rule as MealSections in day_view: all meals with untouched
    // settings, otherwise the chosen meals plus meals that already have a dish.
    final prefs = ref.watch(foodPreferencesValueProvider);
    final shown = [
      for (final m in MealType.values)
        if (prefs == FoodPreferences.defaults ||
            prefs.meals.contains(m) ||
            entriesOnDay.any((e) => e.meal == m))
          m,
    ];
    final picked = _meal;
    final meal = picked != null && shown.contains(picked) ? picked : _defaultMeal(shown, recipe);
    final portions = _portions ?? _clampPortions(widget.initialPortions ?? ref.watch(defaultPortionsProvider));

    final canEdit = ref.watch(canEditPlanProvider);
    final shared = ref.watch(sharedPlanProvider);

    // Why nothing can be added, or why the last try failed: said at the top,
    // where it is seen without scrolling.
    String? note;
    var isError = false;
    var canAdd = false;
    if (!canEdit) {
      note = S.viewOnlyPlan;
    } else if (shared && !isShareableRecipeId(widget.recipeId)) {
      note = S.ownRecipeNotShared;
    } else if (planAsync.hasError) {
      // Without the loaded plan an add would overwrite it: nothing is written.
      note = SPlanAdd.openFailed;
      isError = true;
    } else {
      canAdd = true;
      if (missing) {
        note = SS4.planRecipeGone;
      } else if (_failed) {
        note = SPlanAdd.saveFailed;
        isError = true;
      }
    }
    // Disabled until the plan and the recipe are loaded (see the class comment on data safety).
    final enabled = planAsync.hasValue && recipe != null && !_saving;

    return OSheet(
      title: SPlanAdd.title,
      actionBar: canAdd
          ? ActionBar(
              key: const ValueKey('plan_add_button'),
              primaryLabel: SPlanAdd.add,
              onPrimary: enabled ? () => _add(day, meal, portions) : null,
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (note != null) ...[
            Text(
              note,
              style: theme.textTheme.bodyMedium?.copyWith(color: isError ? theme.colorScheme.error : null),
            ),
            const SizedBox(height: Gap.md),
          ],
          if (recipe != null) ...[
            Text(recipe.title, style: theme.textTheme.titleSmall),
            const SizedBox(height: Gap.xl),
          ],
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (var i = 0; i < _dayCount; i++)
                  _dayItem(theme, DateTime.utc(today.year, today.month, today.day + i), day, planAsync.value),
              ],
            ),
          ),
          const SizedBox(height: Gap.xl),
          ChipRow<MealType>(
            items: [for (final m in shown) ChipItem(value: m, label: mealLabel(m))],
            selected: {meal},
            onTap: (m) => setState(() => _meal = m),
          ),
          const SizedBox(height: Gap.xl),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Gap.md,
              runSpacing: Gap.sm,
              children: [
                Text(SPlanAdd.portions, style: theme.textTheme.bodyLarge),
                QtyStepper(
                  value: portions,
                  min: _minPortions,
                  max: _maxPortions,
                  onChanged: (v) => setState(() => _portions = v),
                  semanticsLabel: SPlanAdd.portions,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _dayItem(ThemeData theme, DateTime date, DateTime day, MealPlan? plan) {
    final scheme = theme.colorScheme;
    final selected = date == day;
    final planned = plan?.entriesOn(date).length ?? 0;
    final ink = selected ? scheme.onPrimaryContainer : scheme.onSurface;
    void pick() => setState(() => _day = date);
    return Semantics(
      key: ValueKey('plan_day_${_isoDate(date)}'),
      container: true,
      button: true,
      selected: selected,
      label: '${weekdayFull(date)}, ${dayMonth(date)}, ${SPlanAdd.planned(planned)}',
      onTap: pick,
      excludeSemantics: true,
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        borderRadius: BorderRadius.circular(Radii.field),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: pick,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minWidth: Gap.minTouch, minHeight: Gap.minTouch),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.sm),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(weekdaysShort[date.weekday - 1], style: theme.textTheme.labelSmall?.copyWith(color: ink)),
                  Text('${date.day}', style: theme.textTheme.titleMedium?.copyWith(color: ink)),
                  const SizedBox(height: Gap.xs),
                  SizedBox(
                    height: 5,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < math.min(planned, 3); i++)
                          Container(
                            width: 5,
                            height: 5,
                            margin: const EdgeInsets.symmetric(horizontal: 1),
                            decoration: BoxDecoration(color: scheme.primary, shape: BoxShape.circle),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The first shown meal that suits the dish, else lunch.
  MealType _defaultMeal(List<MealType> shown, Recipe? recipe) {
    if (recipe != null) {
      for (final m in shown) {
        if (suitsMeal(m, recipe)) return m;
      }
    }
    return MealType.lunch;
  }

  int _clampPortions(int value) =>
      value < _minPortions ? _minPortions : (value > _maxPortions ? _maxPortions : value);

  Future<void> _add(DateTime day, MealType meal, int portions) async {
    if (_saving) return;
    setState(() {
      _saving = true;
      _failed = false;
    });
    final entry = PlanEntry(
      date: day,
      meal: meal,
      recipeId: widget.recipeId,
      portions: portions,
    );
    try {
      await ref.read(mealPlanProvider.notifier).addAll([entry]);
      if (!mounted) return;
      Navigator.of(context).pop(entry);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _failed = true;
      });
    }
  }
}

String _isoDate(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
