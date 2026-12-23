import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/s_s4.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money.dart';
import '../../../core/money/money_format.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/day_rail.dart';
import '../../../core/widgets/o_sheet.dart';
import '../../../core/widgets/skeleton.dart';
import '../../family/data/family_providers.dart';
import '../../family_group/data/data_scope.dart';
import '../../nutrition/data/nutrition_providers.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/presentation/recipe_visual.dart';
import '../data/auto_plan_provider.dart';
import '../data/planner_providers.dart';
import '../domain/auto_plan.dart';
import '../domain/copy_week.dart';
import '../domain/meal_plan.dart';
import '../domain/period_summary.dart';
import '../domain/protein.dart';
import '../domain/shareable_recipe.dart';
import 'auto_plan_swap.dart';
import 'date_labels.dart';
import 'plan_actions.dart';
import '../../../core/l10n/s_q1.dart';

/// "Скласти тиждень": shows the plan the rules would make for the week and adds it
/// to the plan when the person agrees. "Інший варіант" asks for another one, and
/// each dish can be swapped on its own.
Future<void> showAutoPlanSheet(BuildContext context) =>
    showOSheetBuilder<void>(context, (_) => const _AutoPlanSheet());

/// The numbers of the shown plan after a swap.
typedef _Totals = ({Money purchase, int kcal});

class _AutoPlanSheet extends ConsumerStatefulWidget {
  const _AutoPlanSheet();

  @override
  ConsumerState<_AutoPlanSheet> createState() => _AutoPlanSheetState();
}

class _AutoPlanSheetState extends ConsumerState<_AutoPlanSheet> {
  int _variant = 0;

  /// "Скласти заново": the week is full, so the dishes from today on are replaced.
  bool _again = false;

  /// The plan of the rules that [_shown] started from.
  AutoPlanResult? _base;

  /// The dishes on screen, by day and meal; these are the ones that get added.
  List<PlanEntry> _shown = const [];

  /// Null while nothing is swapped: the numbers are those of [_base].
  _Totals? _totals;
  bool _noSwap = false;
  bool _adding = false;

  void _follow(AutoPlanResult? result) {
    if (identical(result, _base)) return;
    _base = result;
    final entries = result?.entries ?? const <PlanEntry>[];
    // The index breaks ties: a main dish stays before its side dish.
    final order = [for (var i = 0; i < entries.length; i++) i]
      ..sort((a, b) {
        final byDate = entries[a].date.compareTo(entries[b].date);
        if (byDate != 0) return byDate;
        final byMeal = entries[a].meal.index.compareTo(entries[b].meal.index);
        return byMeal != 0 ? byMeal : a.compareTo(b);
      });
    _shown = [for (final i in order) entries[i]];
    _totals = null;
    _noSwap = false;
  }

  @override
  Widget build(BuildContext context) {
    // While the dishes are being added the plan changes under the sheet: the
    // preview stays as it was.
    final outcome = _adding
        ? null
        : ref.watch(_again ? autoPlanAgainProvider(_variant) : autoPlanProvider(_variant));
    if (outcome != null) _follow(outcome.result);
    final result = _base;
    final theme = Theme.of(context);

    Widget body;
    if (result == null) {
      body = switch (outcome?.problem) {
        AutoPlanProblem.weekPassed => const _Note(S.autoPlanWeekPassed),
        AutoPlanProblem.noDishes => const _Note(S.autoPlanNoDishes),
        _ => const SkeletonList(),
      };
    } else if (_shown.isEmpty) {
      body = const _Note(S.autoPlanNothingToAdd);
    } else {
      body = _preview(result, outcome);
    }

    final canAdd = !_adding && _shown.isNotEmpty;
    // A full week (no free slot left) offers only "Скласти заново".
    final full = !_again && result != null && _shown.isEmpty && result.totalSlots == 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
          child: Semantics(
            header: true,
            child: Text(S.autoPlanTitle, style: theme.textTheme.titleLarge),
          ),
        ),
        Flexible(child: SingleChildScrollView(child: body)),
        _BottomBar(
          message: _noSwap ? SS2.autoPlanNoSwap : null,
          onAnother: result == null || _adding || full ? null : () => setState(() => _variant++),
          onAccept: canAdd ? _accept : null,
          onAgain: full && !_adding ? _startAgain : null,
        ),
      ],
    );
  }

  /// Kept from the last build of the provider, so that the preview does not
  /// change while adding.
  int _existingSlots = 0;
  DateRange? _week;
  List<PlanEntry> _replaced = const [];

  void _startAgain() => setState(() {
        _again = true;
        _variant = 0;
      });

  /// The week's dishes that stay: in again mode the replaced ones are left out.
  List<PlanEntry> _kept(List<PlanEntry> weekEntries) {
    if (!_again) return weekEntries;
    final replacedIds = {for (final e in _replaced) e.id};
    return [for (final e in weekEntries) if (!replacedIds.contains(e.id)) e];
  }

  Widget _preview(AutoPlanResult result, AutoPlanOutcome? outcome) {
    if (outcome != null) {
      _existingSlots = outcome.existingSlots;
      _week = outcome.week;
      _replaced = outcome.replaced;
    }
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final quiet = theme.textTheme.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final recipes = ref.watch(seedDataProvider).value?.recipesById ?? const <String, Recipe>{};
    final goal = autoPlanDailyKcal(
      members: ref.watch(familySummaryProvider).members,
      personalGoal: ref.watch(effectiveCalorieGoalProvider),
      factor: ref.watch(foodPreferencesValueProvider).goal.kcalFactor,
    );
    final purchase = _totals?.purchase ?? result.purchaseTotal;
    // The provider may drop its flag, so the shown dishes are checked here too.
    final incomplete = result.purchaseIncomplete || _incompleteShown();
    final budget = result.budget;
    final over = budget != null && purchase.kopecks > budget.kopecks ? purchase - budget : null;

    final days = <DateTime, Map<MealType, List<int>>>{};
    for (final (i, e) in _shown.indexed) {
      days.putIfAbsent(e.date, () => {}).putIfAbsent(e.meal, () => []).add(i);
    }

    final purchaseText = '${formatUah(purchase, withKopecks: false, withCurrency: false)}\u00a0${SQ1.uah}';
    return Padding(
      padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            SS2.autoPlanSummary(
              _shown.length,
              incomplete ? SS4.atLeast(purchaseText) : purchaseText,
            ),
            style: theme.textTheme.titleSmall,
          ),
          Text(SS2.autoPlanKcal(_totals?.kcal ?? result.avgKcalPerDay, goal), style: quiet),
          const SizedBox(height: Gap.xs),
          if (budget == null)
            Text(S.autoPlanNoBudget, style: quiet)
          else if (over == null)
            Text(SS2.autoPlanWithinBudget, style: quiet)
          else
            Text(
              SS2.autoPlanOverBudget(formatUah(over, withKopecks: false)),
              style: theme.textTheme.bodySmall?.copyWith(color: scheme.tertiary),
            ),
          if (incomplete) Text(SS2.autoPlanIncomplete, style: quiet),
          if (!result.isComplete)
            Text(S.autoPlanPartial(result.filledSlots, result.totalSlots), style: quiet),
          if (_again)
            Text(SS2.autoPlanReplaces(_replaced.length), style: quiet)
          else if (_existingSlots > 0)
            Text(S.autoPlanFillsEmpty(_existingSlots), style: quiet),
          for (final day in days.entries) ...[
            const SizedBox(height: Gap.xl),
            Semantics(
              header: true,
              child: Text(
                '${weekdayFull(day.key)}, ${dayMonth(day.key)}',
                style: theme.textTheme.titleMedium,
              ),
            ),
            const SizedBox(height: Gap.md),
            DayRail(
              items: [
                for (final meal in day.value.entries)
                  DayRailItem(
                    node: DayNode.filled,
                    label: mealLabel(meal.key),
                    child: Column(
                      children: [
                        for (final i in meal.value)
                          _DishRow(
                            index: i,
                            entry: _shown[i],
                            recipe: recipes[_shown[i].recipeId],
                            onSwap: _adding ? null : () => _swap(i),
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  /// The purchase and the rest of the week with [entries] in it.
  PeriodSummary? _summary(List<PlanEntry> entries) {
    final week = _week;
    final data = ref.read(seedDataProvider).value;
    final plan = ref.read(mealPlanProvider).value;
    final calc = ref.read(costCalculatorProvider);
    final builder = ref.read(shoppingBuilderProvider);
    if (week == null || data == null || plan == null || calc == null || builder == null) {
      return null;
    }
    return summarizePeriod(
      plan: MealPlan([..._kept(plan.entriesIn(week)), ...entries]),
      range: week,
      recipes: data.recipesById,
      calculator: calc,
      shoppingBuilder: builder,
      cityId: ref.read(selectedCityProvider).id,
    );
  }

  /// True when some price is missing, so the sum of the shown plan is too low.
  bool _incompleteShown() {
    // Rebuilt when the prices arrive or the city changes.
    final calc = ref.watch(costCalculatorProvider);
    final cityId = ref.watch(selectedCityProvider).id;
    final pantry = ref.watch(shoppingBuilderProvider)?.pantry ?? const <String>{};
    final recipes = ref.watch(seedDataProvider).value?.recipesById;
    if (calc == null || recipes == null) return false;
    final unpriced = _shown.any((e) {
      final r = recipes[e.recipeId];
      return r != null &&
          calc
              .dishCost(r, portions: e.portions, cityId: cityId)
              .missingIngredientIds
              .difference(pantry)
              .isNotEmpty;
    });
    return unpriced || (_summary(_shown)?.hasMissingPrices ?? false);
  }

  void _swap(int index) {
    final base = _base;
    final week = _week;
    final data = ref.read(seedDataProvider).value;
    final plan = ref.read(mealPlanProvider).value;
    final calc = ref.read(costCalculatorProvider);
    final nutrition = ref.read(nutritionCalculatorProvider);
    if (base == null || week == null || data == null || plan == null) return;
    if (calc == null || nutrition == null || ref.read(shoppingBuilderProvider) == null) return;
    final entry = _shown[index];
    final current = data.recipesById[entry.recipeId];
    if (current == null) return;

    final family = ref.read(familySummaryProvider);
    final fits = ref.read(recipeAutoFitProvider);
    final shared = ref.read(sharedPlanProvider);
    final existing = _kept(plan.entriesIn(week));

    PlanEntry entryFor(Recipe r) => PlanEntry(
          date: entry.date,
          meal: entry.meal,
          recipeId: r.id,
          portions: family.defaultPortionsFor(r.portionGroup),
        );
    List<PlanEntry> replaced(PlanEntry e) => [..._shown]..[index] = e;

    final budget = base.budget;
    final total = _totals?.purchase ?? base.purchaseTotal;
    // A plan that is already over the budget must at least not get dearer.
    final limit = budget == null
        ? null
        : total.kopecks > budget.kopecks
            ? total
            : budget;

    final next = nextSwapDish(
      current: current,
      meal: entry.meal,
      date: entry.date,
      pool: [
        for (final r in data.recipes)
          if (fits(r) && (!shared || isShareableRecipeId(r.id))) r,
      ],
      hasProtein: (r) => hasProtein(r, data.ingredients),
      avoidIds: {
        for (final (i, e) in _shown.indexed)
          if (i != index) e.recipeId,
        for (final e in existing) e.recipeId,
      },
      forbiddenIds: {
        for (final (i, e) in _shown.indexed)
          if (i != index && e.date == entry.date && e.meal == entry.meal) e.recipeId,
        for (final e in existing)
          if (e.date == entry.date && e.meal == entry.meal) e.recipeId,
      },
      fitsBudget: (r) =>
          limit == null ||
          _summary(replaced(entryFor(r)))!.purchaseTotal.kopecks <= limit.kopecks,
    );
    if (next == null) {
      setState(() => _noSwap = true);
      return;
    }

    final entries = replaced(entryFor(next));
    final after = _summary(entries)!;
    final kcalByDay = <DateTime, int>{};
    for (final e in entries) {
      final r = data.recipesById[e.recipeId];
      if (r == null) continue;
      final kcal = nutrition.recipe(r, portions: r.servings).perServingKcal * e.portions;
      kcalByDay[e.date] = (kcalByDay[e.date] ?? 0) + kcal;
    }
    setState(() {
      _shown = entries;
      _noSwap = false;
      _totals = (
        purchase: after.purchaseTotal,
        kcal: kcalByDay.isEmpty
            ? 0
            : (kcalByDay.values.fold(0, (a, b) => a + b) / kcalByDay.length).round(),
      );
    });
  }

  Future<void> _accept() async {
    final navigator = Navigator.of(context);
    final route = ModalRoute.of(context);
    final entries = _shown;
    setState(() => _adding = true);
    final removed = _again ? _replaced : const <PlanEntry>[];
    await applyPlanChange(
      context,
      ref,
      WeekChange(added: entries, removed: removed),
      message: S.autoPlanDone,
    );
    // The person may have closed the sheet in the meantime.
    if (route?.isCurrent ?? false) navigator.pop();
  }
}

/// A state without dishes: why there is nothing to show.
class _Note extends StatelessWidget {
  const _Note(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.x3),
        child: Text(text, textAlign: TextAlign.center),
      );
}

class _DishRow extends StatelessWidget {
  const _DishRow({required this.index, required this.entry, required this.recipe, this.onSwap});

  final int index;
  final PlanEntry entry;
  final Recipe? recipe;
  final VoidCallback? onSwap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dish = recipe;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Row(
        children: [
          if (dish != null) ...[
            ExcludeSemantics(child: RecipePicture(recipe: dish, size: 56)),
            const SizedBox(width: Gap.md),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dish?.title ?? entry.recipeId,
                  key: const ValueKey('auto_plan_dish_title'),
                  style: theme.textTheme.bodyLarge,
                ),
                Text(
                  [
                    servingsText(entry.portions),
                    if (dish != null) formatMinutes(dish.minutes),
                  ].join(' · '),
                  style: theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
          IconButton(
            key: ValueKey('swap_$index'),
            tooltip: SS2.autoPlanSwap,
            constraints: const BoxConstraints(minWidth: Gap.minTouch, minHeight: Gap.minTouch),
            icon: const Icon(Icons.swap_horiz_rounded),
            onPressed: onSwap,
          ),
        ],
      ),
    );
  }
}

/// Looks like an [ActionBar]; it is a local one because its buttons carry keys.
class _BottomBar extends StatelessWidget {
  const _BottomBar({this.message, this.onAnother, this.onAccept, this.onAgain});

  final String? message;
  final VoidCallback? onAnother;
  final VoidCallback? onAccept;

  /// When set, it is the only button: the week is full.
  final VoidCallback? onAgain;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);

    double textWidth(String value) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: theme.textTheme.labelLarge),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final primary = FilledButton(
      key: const ValueKey('auto_plan_accept'),
      onPressed: onAccept,
      child: const Text(S.autoPlanAccept, textAlign: TextAlign.center),
    );
    final secondary = FilledButton.tonal(
      key: const ValueKey('auto_plan_another'),
      onPressed: onAnother,
      child: const Text(S.autoPlanAnother, textAlign: TextAlign.center),
    );

    final buttons = onAgain != null
        ? FilledButton(
            key: const ValueKey('auto_plan_again'),
            onPressed: onAgain,
            child: Text(SS2.autoPlanAgain, textAlign: TextAlign.center),
          )
        : LayoutBuilder(builder: (context, box) {
      final needed = textWidth(S.autoPlanAccept) + textWidth(S.autoPlanAnother) + Gap.x4 * 2 + Gap.sm;
      if (needed <= box.maxWidth) {
        return Row(
          children: [secondary, const SizedBox(width: Gap.sm), Expanded(child: primary)],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [primary, const SizedBox(height: Gap.sm), secondary],
      );
    });

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        boxShadow: Shadows.e2(theme.brightness),
        border: theme.brightness == Brightness.dark
            ? Border(top: BorderSide(color: colors.hairline))
            : null,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // A snack bar would be hidden behind the sheet, so it is said here.
              if (message != null) ...[
                Semantics(
                  liveRegion: true,
                  child: Text(message!, textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
                ),
                const SizedBox(height: Gap.sm),
              ],
              buttons,
            ],
          ),
        ),
      ),
    );
  }
}
