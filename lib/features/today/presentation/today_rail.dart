import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s1.dart';
import '../../../core/l10n/strings.dart';
import '../../planner/presentation/date_labels.dart';
import '../../planner/presentation/shown_sum.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../../core/widgets/widgets.dart';
import '../../family/data/family_providers.dart';
import '../../family_group/data/data_scope.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/batch_plan.dart';
import '../../planner/domain/copy_week.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/presentation/recipe_picker.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/domain/storage.dart';
import '../../recipes/presentation/recipe_visual.dart';

/// Usual start of each meal, in minutes from midnight.
const _mealTimes = {
  MealType.breakfast: 8 * 60,
  MealType.lunch: 13 * 60,
  MealType.snack: 16 * 60,
  MealType.dinner: 19 * 60,
};

/// The meal of [meals] closest to [now]; of two equally close, the earlier one.
MealType? nearestMeal(Iterable<MealType> meals, DateTime now) {
  final minute = now.hour * 60 + now.minute;
  int distance(MealType m) => (_mealTimes[m]! - minute).abs();
  MealType? best;
  for (final m in meals) {
    final b = best;
    if (b == null ||
        distance(m) < distance(b) ||
        (distance(m) == distance(b) && _mealTimes[m]! < _mealTimes[b]!)) {
      best = m;
    }
  }
  return best;
}

String _addLabel(MealType m) => switch (m) {
      MealType.breakfast => SS1.addBreakfast,
      MealType.lunch => SS1.addLunch,
      MealType.dinner => SS1.addDinner,
      MealType.snack => SS1.addSnack,
    };

/// "Schedule of the day": every meal as a stop on the line.
class DaySchedule extends ConsumerWidget {
  const DaySchedule({super.key, required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final recipes = ref.watch(seedDataProvider).value?.recipesById ?? const {};
    final entries = [
      for (final e in ref.watch(mealPlanProvider).value?.entriesOn(today) ?? const <PlanEntry>[])
        if (recipes.containsKey(e.recipeId)) e,
    ];
    final prefs = ref.watch(foodPreferencesValueProvider);
    final canEdit = ref.watch(canEditPlanProvider);
    final next = nearestMeal({for (final e in entries) e.meal}, now);
    final theme = Theme.of(context);

    final plan = ref.watch(mealPlanProvider).value;
    // A dish of a batch that is not cooked today has no "cook" button.
    bool cookable(PlanEntry e) {
      final c = plan == null ? null : cookingOf(plan, e);
      return c == null || c.isCookDay;
    }

    final items = <DayRailItem>[];
    for (final meal in MealType.values) {
      final dishes = entries.where((e) => e.meal == meal).toList();
      if (dishes.isEmpty && !prefs.meals.contains(meal)) continue;
      // The cook button goes to the first cookable dish of the next meal.
      final cookIndex = meal == next ? dishes.indexWhere(cookable) : -1;
      items.add(DayRailItem(
        label: mealLabel(meal),
        node: dishes.isEmpty
            ? DayNode.empty
            : meal == next
                ? DayNode.now
                : DayNode.filled,
        child: dishes.isEmpty
            ? (canEdit ? _AddButton(day: today, meal: meal) : const SizedBox.shrink())
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, entry) in dishes.indexed) ...[
                    if (i > 0) const SizedBox(height: Gap.md),
                    _DishCard(
                      entry: entry,
                      recipe: recipes[entry.recipeId]!,
                      cook: i == cookIndex,
                    ),
                  ],
                ],
              ),
      ));
    }

    void openDay() {
      ref.read(plannerViewProvider.notifier).goToDay(today);
      context.go('/planner');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionHeader(
          SS1.schedule,
          actionLabel: SS1.openDay,
          onAction: openDay,
        ),
        const SizedBox(height: Gap.sm),
        if (entries.isEmpty) ...[
          Text(
            SS1.nothingToday,
            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          const SizedBox(height: Gap.md),
        ],
        DayRail(items: items),
      ],
    );
  }
}

class _AddButton extends ConsumerWidget {
  const _AddButton({required this.day, required this.meal});

  final DateTime day;
  final MealType meal;

  Future<void> _add(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(mealPlanProvider.notifier);
    final family = ref.read(familySummaryProvider);
    final recipe = await pickRecipe(context, meal: meal);
    if (recipe == null) return;
    void failed() => messenger.showSnackBar(const SnackBar(content: Text(SS1.saveFailed)));
    try {
      await notifier.add(
        date: day,
        meal: meal,
        recipeId: recipe.id,
        portions: family.defaultPortionsFor(recipe.portionGroup),
      );
    } on StorageWriteException {
      failed();
    } on StateError {
      failed();
    } on PlanReadOnlyException {
      failed();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Align(
        alignment: Alignment.centerLeft,
        child: TextButton.icon(
          onPressed: () => _add(context, ref),
          icon: const Icon(Icons.add_rounded, size: 20),
          label: Text(_addLabel(meal)),
        ),
      );
}

class _DishCard extends ConsumerWidget {
  const _DishCard({required this.entry, required this.recipe, required this.cook});

  final PlanEntry entry;
  final Recipe recipe;

  /// The one dish of the screen that gets the "cook" button.
  final bool cook;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cost = ref.watch(costCalculatorProvider)?.dishCost(
          recipe,
          portions: entry.portions,
          cityId: ref.watch(selectedCityProvider).id,
        );
    final plan = ref.watch(mealPlanProvider).value;
    final batch = plan == null ? null : batchInfoOf(plan, entry, recipe);
    final cooking = plan == null ? null : cookingOf(plan, entry);
    final cookable = cooking == null || cooking.isCookDay;
    final theme = Theme.of(context);

    final price = cost == null
        ? null
        : shownSum(cost.totalUsed, incomplete: !cost.isComplete);
    // The whole batch is cooked at once: the cook screen gets all its portions.
    final total = cooking?.totalPortions ?? entry.portions;
    final cookPortions = total > 99 ? 99 : total;

    return OCard(
      onTap: () => context.push('/recipes/${recipe.id}'),
      padding: const EdgeInsets.all(Gap.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(child: RecipePicture(recipe: recipe, size: 56)),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(recipe.title, style: theme.textTheme.titleMedium),
                    if (batch != null && batch.expired) const _ExpiredLabel(),
                    if (batch != null && !batch.isCookDay && !batch.expired)
                      Text(
                        batchFromText(batch),
                        style: theme.textTheme.bodySmall
                            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    const SizedBox(height: Gap.xs),
                    Text(
                      [servingsText(entry.portions), ?price].join(' · '),
                      style: theme.textTheme.bodyMedium
                          ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (cook && cookable) ...[
            const SizedBox(height: Gap.sm),
            Wrap(
              alignment: WrapAlignment.end,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Gap.sm,
              children: [
                if (cooking != null && cooking.days > 1)
                  Text(
                    SS1.forDays(daysText(cooking.days)),
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                FilledButton.tonal(
                  style: FilledButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => context.push('/cook/${recipe.id}?p=$cookPortions'),
                  child: const Text(SS1.cook),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

/// Warns that the batch this portion comes from is too old.
class _ExpiredLabel extends StatelessWidget {
  const _ExpiredLabel();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Gap.xs),
      child: Text(
        S.batchExpired,
        style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.error),
      ),
    );
  }
}
