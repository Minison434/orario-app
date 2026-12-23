import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../budget/data/budget_providers.dart';
import '../../budget/domain/budget_plan.dart';
import '../../family/data/family_providers.dart';
import '../../family/domain/family.dart';
import '../../family_group/data/data_scope.dart';
import '../../nutrition/data/nutrition_providers.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../prices/domain/price.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';
import '../domain/auto_plan.dart';
import '../domain/cost_calculator.dart';
import '../domain/meal_plan.dart';
import '../domain/protein.dart';
import '../domain/period_summary.dart';
import '../domain/shareable_recipe.dart';
import 'planner_providers.dart';

/// Starch products that make a dish filling on their own: two of them on one plate are too much.
const _starchProducts = ['potato', 'rice', 'buckwheat', 'pasta', 'millet', 'pearl_barley'];

/// Whether [second] may be served with [main] in one meal: not the same starch twice, and a starchy
/// second dish only with a main that has no starch of its own (soups count as complete mains).
bool _pairsOk(Recipe main, Recipe second, Map<String, Ingredient> ingredients) {
  for (final id in _starchProducts) {
    final inMain = main.ingredients.any((l) => l.ingredientId == id);
    final inSecond = second.ingredients.any((l) => l.ingredientId == id);
    if (inMain && inSecond) return false;
  }
  final mainNeedsSide = needsSideDish(main, ingredients);
  if (!mainNeedsSide && carbGramsPerServing(second, ingredients) >= minCarbGramsPerServing) return false;
  return true;
}

/// The products of a dish as the shopping list counts them: converted to the pack unit, without
/// the lines that have no price or no conversion and the [pantry] ones (they cost nothing
/// there either).
List<PackNeed> _packNeeds(
  Recipe recipe,
  int portions,
  Map<String, Ingredient> ingredients,
  Price? Function(String) priceOf,
  Set<String> pantry,
) {
  final needs = <PackNeed>[];
  for (final line in recipe.ingredients) {
    if (pantry.contains(line.ingredientId)) continue;
    final price = priceOf(line.ingredientId);
    if (price == null) continue;
    final quantity = scaledQuantity(line, recipe, portions).convertTo(
      price.packSize.dimension,
      gramsPerLiter: ingredients[line.ingredientId]?.gramsPerLiter,
      gramsPerPiece: ingredients[line.ingredientId]?.gramsPerPiece,
    );
    if (quantity == null) continue;
    needs.add(PackNeed(
      key: line.ingredientId,
      milli: quantity.milli,
      packMilli: price.packSize.milli,
      minPacks: price.minPacks,
      packKopecks: price.shelfPrice.kopecks,
    ));
  }
  return needs;
}

/// Why there is nothing to show.
enum AutoPlanProblem { loading, weekPassed, noDishes }

/// What "Скласти тиждень" offers for the week of the planner.
class AutoPlanOutcome {
  const AutoPlanOutcome.ok(AutoPlanResult this.result, this.week, this.existingSlots, {this.replaced = const []})
      : problem = null;
  const AutoPlanOutcome.problem(AutoPlanProblem this.problem)
      : result = null,
        week = null,
        existingSlots = 0,
        replaced = const [];

  final AutoPlanResult? result;
  final DateRange? week;
  final AutoPlanProblem? problem;

  /// Dishes of the week that are already in the plan and are left alone.
  final int existingSlots;

  /// Dishes of the week that the again mode ("Скласти заново") takes out of the plan.
  final List<PlanEntry> replaced;
}

/// Calories a day the auto plan aims at. The diet goal is the user's choice for
/// adults: it never changes what children and teenagers need.
int autoPlanDailyKcal({required List<FamilyMember> members, required int personalGoal, required double factor}) {
  if (members.isEmpty) return max(800, (personalGoal * factor).round());
  var adults = 0;
  var minors = 0;
  for (final m in members) {
    switch (m.type) {
      case MemberType.adult || MemberType.senior: adults += m.kcalGoal;
      case MemberType.teen || MemberType.child || MemberType.toddler: minors += m.kcalGoal;
    }
  }
  return max(800, (adults * factor).round() + minors);
}

/// The plan for the week that holds the planner's date, built from the person's
/// settings (meals, allergens, equipment, goal), the family, the budget and the
/// same prices and shopping list the "Покупки" tab uses. [variant] 0, 1, 2...
/// gives different plans from the same rules.
final autoPlanProvider = Provider.autoDispose.family<AutoPlanOutcome, int>((ref, variant) => _autoPlan(ref, variant));

/// The same plan for a week that is already full: the dishes from today on in the meals of the
/// preferences are replaced ("Скласти заново"). The rest of the week stays as it is.
final autoPlanAgainProvider = Provider.autoDispose.family<AutoPlanOutcome, int>(
  (ref, variant) => _autoPlan(ref, variant, again: true),
);

AutoPlanOutcome _autoPlan(Ref ref, int variant, {bool again = false}) {
  final data = ref.watch(seedDataProvider).value;
  final plan = ref.watch(mealPlanProvider).value;
  final calc = ref.watch(costCalculatorProvider);
  final nutrition = ref.watch(nutritionCalculatorProvider);
  final builder = ref.watch(shoppingBuilderProvider);
  if (data == null || plan == null || calc == null || nutrition == null || builder == null) {
    return const AutoPlanOutcome.problem(AutoPlanProblem.loading);
  }

  final view = ref.watch(plannerViewProvider);
  final week = DateRange.week(view.anchor);
  final today = dateOnly(ref.watch(todayProvider));
  // Days that are over are not planned.
  final days = [for (final d in week.dates) if (!d.isBefore(today)) d];
  if (days.isEmpty) return const AutoPlanOutcome.problem(AutoPlanProblem.weekPassed);

  final prefs = ref.watch(foodPreferencesValueProvider);
  final family = ref.watch(familySummaryProvider);
  final basePortions = family.defaultPortionsFor(null);
  // Each dish gets the portions the family rule gives its dish group, the same as when
  // adding a dish by hand. buildAutoPlan works with one number of portions, so a dish's
  // per-serving values are scaled to that number: value * basePortions is then the value
  // of the dish at its own portions.
  int portionsOf(Recipe? r) => family.defaultPortionsFor(r?.portionGroup);
  PlanEntry withOwnPortions(PlanEntry e) => e.copyWith(portions: portionsOf(data.recipesById[e.recipeId]));
  final fits = ref.watch(recipeAutoFitProvider);
  final shared = ref.watch(sharedPlanProvider);
  final recipes = [
    for (final r in data.recipes)
      if (fits(r) && (!shared || isShareableRecipeId(r.id))) r,
  ];
  if (recipes.isEmpty) return const AutoPlanOutcome.problem(AutoPlanProblem.noDishes);

  final city = ref.watch(selectedCityProvider);
  final budgetState = ref.watch(budgetProvider);
  // A budget that is still loading is not "no budget".
  if (!budgetState.hasValue && !budgetState.hasError) {
    return const AutoPlanOutcome.problem(AutoPlanProblem.loading);
  }
  final setting = budgetState.value;
  // Again: the dishes to replace are taken out of the existing ones, so their slots are free.
  final replaced = <PlanEntry>[];
  final existing = <PlanEntry>[];
  for (final e in plan.entriesIn(week)) {
    if (again && !e.date.isBefore(today) && prefs.meals.contains(e.meal)) {
      replaced.add(e);
    } else {
      existing.add(e);
    }
  }
  final existingIds = {for (final e in existing) e.id};

  // Another variant has to differ from the one before it, so that one is calculated first.
  // Again with variant 0 the new plan must differ from the dishes it replaces.
  final List<PlanEntry>? previous;
  if (again && variant == 0) {
    previous = replaced;
  } else if (variant > 0) {
    previous = ref
        .watch(again ? autoPlanAgainProvider(variant - 1) : autoPlanProvider(variant - 1))
        .result
        ?.entries;
  } else {
    previous = null;
  }
  // The cheapest price of a product is looked up once: the search asks for it many times.
  final prices = <String, Price?>{};

  final result = buildAutoPlan(AutoPlanInput(
    days: days,
    meals: prefs.meals,
    recipes: recipes,
    portions: basePortions,
    dailyKcal: autoPlanDailyKcal(
      members: family.members,
      personalGoal: ref.watch(effectiveCalorieGoalProvider),
      factor: prefs.goal.kcalFactor,
    ),
    kcalPerServing: (r) {
      final kcal = nutrition.recipe(r, portions: r.servings).perServingKcal;
      return (kcal * portionsOf(r) / basePortions).round();
    },
    dishCostPerServing: (r) {
      final perServing = calc.dishCost(r, portions: r.servings, cityId: city.id).perServing;
      return perServing.timesRatio(portionsOf(r), basePortions);
    },
    purchaseCost: (entries) => summarizePeriod(
      // Existing dishes keep their portions; new ones get their own.
      plan: MealPlan([
        for (final e in entries) existingIds.contains(e.id) ? e : withOwnPortions(e),
      ]),
      range: week,
      recipes: data.recipesById,
      calculator: calc,
      shoppingBuilder: builder,
      cityId: city.id,
    ).purchaseTotal,
    hasUnpricedItems: (entries) => summarizePeriod(
      plan: MealPlan(entries),
      range: week,
      recipes: data.recipesById,
      calculator: calc,
      shoppingBuilder: builder,
      cityId: city.id,
    ).hasMissingPrices,
    budget: setting == null ? null : deriveBudgets(setting, week.start).week,
    existing: existing,
    variant: variant,
    previous: [for (final e in previous ?? const <PlanEntry>[]) e.recipeId],
    packNeeds: (entry) {
      final e = existingIds.contains(entry.id) ? entry : withOwnPortions(entry);
      final recipe = data.recipesById[e.recipeId];
      if (recipe == null) return const [];
      return _packNeeds(recipe, e.portions, data.ingredients,
          (id) => prices.putIfAbsent(id, () => calc.priceBook.cheapest(id, city.id)), builder.pantry);
    },
    hasProtein: (r) => hasProtein(r, data.ingredients),
    mainProtein: (r) => mainProteinOf(r, data.ingredients),
    needsSide: (r) => needsSideDish(r, data.ingredients),
    pairs: (main, second) => _pairsOk(main, second, data.ingredients),
  ));
  final ownPortions = AutoPlanResult(
    entries: [for (final e in result.entries) withOwnPortions(e)],
    purchaseTotal: result.purchaseTotal,
    budget: result.budget,
    avgKcalPerDay: result.avgKcalPerDay,
    filledSlots: result.filledSlots,
    totalSlots: result.totalSlots,
    purchaseIncomplete: result.purchaseIncomplete,
  );
  return AutoPlanOutcome.ok(ownPortions, week, existing.length, replaced: replaced);
}
