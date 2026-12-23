import 'dart:math';

import '../../../core/money/money.dart';
import '../../recipes/domain/recipe.dart';
import 'auto_plan_rules.dart';
import 'meal_plan.dart';

/// One product a dish needs from the shop, the way the shopping list counts it.
class PackNeed {
  const PackNeed({
    required this.key,
    required this.milli,
    required this.packMilli,
    required this.minPacks,
    required this.packKopecks,
  });

  /// The product; needs with the same key are bought together.
  final String key;

  /// The quantity the dish needs, in the unit of the pack.
  final int milli;
  final int packMilli;
  final int minPacks;
  final int packKopecks;
}

/// What the generator needs. Everything about money and calories comes in as
/// functions, so the rules can be tested without the whole app.
class AutoPlanInput {
  AutoPlanInput({
    required this.days,
    required this.meals,
    required this.recipes,
    required this.portions,
    required this.dailyKcal,
    required this.kcalPerServing,
    required this.dishCostPerServing,
    required this.purchaseCost,
    this.budget,
    this.existing = const [],
    this.variant = 0,
    this.hasProtein = _always,
    this.mainProtein = _noProtein,
    this.needsSide = _never,
    this.pairs = _alwaysPairs,
    this.hasUnpricedItems,
    this.packNeeds,
    this.previous = const [],
  })  : assert(portions > 0),
        assert(dailyKcal > 0);

  /// The dates to plan (a week, usually).
  final List<DateTime> days;

  /// The meals of a day, in order.
  final List<MealType> meals;

  /// Dishes that may be planned: the ones that fit allergens and equipment.
  final List<Recipe> recipes;

  /// Portions to cook for each dish.
  final int portions;

  /// Calories the person (or the whole family) wants a day.
  final int dailyKcal;

  /// Calories of one serving; null when a product has no energy value.
  final int? Function(Recipe) kcalPerServing;

  /// Cost of one serving by the used quantity; null when a price is unknown.
  final Money? Function(Recipe) dishCostPerServing;

  /// What the whole plan costs to buy (whole packs), the number the budget is
  /// compared with. Gets the entries already in the plan plus the new ones.
  final Money Function(List<PlanEntry>) purchaseCost;

  /// The money for the period; null means no limit.
  final Money? budget;

  /// Dishes already in the plan for these days. They are kept and their slots
  /// are not filled again.
  final List<PlanEntry> existing;

  /// Another number gives another plan from the same rules ("Інший варіант").
  final int variant;

  /// Whether a dish has a source of protein. Lunch and dinner are real dishes with protein,
  /// not potatoes or rice with vegetables alone; they fall back to the rest only when nothing else is left.
  final bool Function(Recipe) hasProtein;

  /// The product that gives a dish most of its protein ("sausages", "egg"), so the same one is not
  /// served day after day; null when unknown.
  final String? Function(Recipe) mainProtein;

  /// Whether a main dish is incomplete without a side dish (cutlets, a chicken fillet: no potatoes,
  /// rice or pasta in them). Such a dish gets a side dish in the same meal.
  final bool Function(Recipe) needsSide;

  /// Whether a main dish and a second dish may be served together (false for two dishes with the
  /// same starch, or a starchy second dish with a main that has its own starch).
  final bool Function(Recipe main, Recipe second) pairs;

  /// Whether the shopping list of these entries has items without a price. Null means unknown.
  final bool Function(List<PlanEntry>)? hasUnpricedItems;

  /// The products of one entry. Must add up to [purchaseCost]; it only makes the search for a
  /// cheaper plan much faster. Null means the search asks [purchaseCost] and looks less far.
  final List<PackNeed> Function(PlanEntry)? packNeeds;

  /// Recipe ids of the plan made with the previous [variant]; at least a third of the new plan
  /// is made of other dishes when the pool allows it.
  final List<String> previous;
}

bool _always(Recipe _) => true;
bool _never(Recipe _) => false;
String? _noProtein(Recipe _) => null;
bool _alwaysPairs(Recipe _, Recipe _) => true;

class AutoPlanResult {
  const AutoPlanResult({
    required this.entries,
    required this.purchaseTotal,
    required this.budget,
    required this.avgKcalPerDay,
    required this.filledSlots,
    required this.totalSlots,
    required this.purchaseIncomplete,
  });

  /// The new entries only (not the ones that were there before). A meal can have two: a main
  /// dish and its side dish.
  final List<PlanEntry> entries;

  /// Cost of buying everything for the plan (existing dishes included).
  final Money purchaseTotal;
  final Money? budget;

  /// Average calories a day over the days that got dishes.
  final int avgKcalPerDay;
  final int filledSlots;
  final int totalSlots;

  /// True when some dish has no price or the shopping list has unpriced items:
  /// the purchase total is not the full cost.
  final bool purchaseIncomplete;

  /// How much the plan goes over the budget; null when there is no budget or
  /// it holds.
  Money? get overBudget {
    final b = budget;
    if (b == null || purchaseTotal.kopecks <= b.kopecks) return null;
    return purchaseTotal - b;
  }

  bool get isComplete => filledSlots == totalSlots;
}

/// Share of the day's calories a meal should give.
const _mealShare = {
  MealType.breakfast: 0.25,
  MealType.lunch: 0.35,
  MealType.dinner: 0.30,
  MealType.snack: 0.10,
};

/// A breakfast dish (cottage cheese pancakes, porridge) is a poor lunch or dinner.
const _breakfastAtMainMealPenalty = 0.5;

/// The same main protein (sausages, say) is not repeated within this many days.
const _noRepeatProteinDays = 2;
const _proteinRepeatPenalty = 0.5;

/// The same dish is not offered again within this many days.
const _noRepeatDays = 3;

/// Calories of a second dish counted into a main dish's meal when it will get one (per serving).
const _assumedSideKcal = 200;

/// Each day keeps at least this share of the calories its meals aim at.
const _floorShare = 0.8;

/// A main dish below this share of its meal's calories gets a second dish when one brings it closer.
const _secondDishBelowShare = 0.65;

/// Dishes that share ingredients are bought in the same packs: their cost counts less by this much.
const _packOverlapDiscount = 0.6;

/// Random extra weight of a dish that is only on some plans (kept for the whole plan).
const _moodWeight = 0.45;

/// Random extra weight per slot.
const _slotNoiseWeight = 0.1;

/// How many times the search may ask [AutoPlanInput.purchaseCost] when there are no [AutoPlanInput.packNeeds].
const _maxSlowEvaluations = 3000;

/// Penalty of a dish that was in the plan of the previous variant.
const _previousPenalty = 0.3;

/// The same for the search: there a third of new dishes is required anyway, so the rest is
/// free to be cheap.
const _previousSearchPenalty = 0.05;

/// The same when only a broken limit is mended: a dish of the previous plan is taken as a last resort.
const _previousMendPenalty = 5.0;

/// What one unit of dish quality is worth in the search, as a share of a typical dish cost.
const _qualityWorth = 0.15;

/// How many second dishes are tried with another main dish that needs one.
const _newSecondsTried = 3;

/// How many times the search shakes a local best plan and goes down again.
const _shakes = 2;

/// How many meals one shake changes.
const _shakeSize = 3;

/// A plan with the soft limits replaces a strict one that does not fit the budget when it fits, or
/// when it is over by this many percent of the budget less.
const _softGainPercent = 5;

/// Money (kopecks) the search would rather pay than take one dish of a starch above the weekly limit.
const _starchPenalty = 100000.0;

/// The same for one break of the 3-day rule or of the weekly limit of a dish.
const _ruleBreakPenalty = 1e6;

/// The annealing search for a cheaper plan: moves tried, start and end temperature (kopecks), and
/// the chance to put a new dish into two days at once, so that its packs are used up.
const _annealMoves = 15000;
const _annealStartTemperature = 6000.0;
const _annealEndTemperature = 600.0;
const _annealPairChance = 0.9;
const _annealPairDays = 3;

/// Kopecks per kcal under the floor of a day, per missing new dish, and the share of the quality
/// weight that the annealing uses.
const _annealKcalCost = 60.0;
const _annealFreshCost = 60000.0;
const _annealQualityShare = 0.2;

bool _isMainMeal(MealType m) => m == MealType.lunch || m == MealType.dinner;

/// What was picked for one meal slot: the main dish and, when it gets one, a second dish.
class _Pick {
  _Pick(this.dayIndex, this.date, this.meal, this.main, [this.side]);

  final int dayIndex;
  final DateTime date;
  final MealType meal;
  Recipe main;
  Recipe? side;

  /// Calories and main protein of the dishes, kept by the search.
  int kcal = 0;
  String? protein;
}

/// One dish already in the plan (an existing entry or a pick), as the rules see it.
class _Use {
  const _Use({required this.id, required this.day, required this.protein, required this.ingredients});

  final String id;

  /// Index of the day in the planned days; far away when the day is not planned.
  final int day;
  final String? protein;
  final Set<String> ingredients;
}

Set<String> _ingredientIds(Recipe r) => {for (final line in r.ingredients) line.ingredientId};

Set<String> _usedIngredients(List<_Use> uses) => {for (final u in uses) ...u.ingredients};

/// Share of [ids] that are already in [used].
double _overlap(Set<String> ids, Set<String> used) => ids.isEmpty ? 0 : ids.where(used.contains).length / ids.length;

bool _repeatsNear(String id, int day, List<_Use> uses) =>
    uses.any((u) => u.id == id && (u.day - day).abs() < _noRepeatDays);

/// The soft repeat penalty: a dish close to its last use, plus [usesWeight] for each use.
double _repeatTerm(String id, int day, List<_Use> uses, double usesWeight) {
  final near = _repeatsNear(id, day, uses) ? 1.0 : 0.0;
  return near + usesWeight * uses.where((u) => u.id == id).length;
}

/// Builds a plan for the empty slots of [input.days]: dishes that suit each meal,
/// calories close to the goal, no repeats close together, and, with a budget,
/// the cheapest set it can find that stays inside it.
AutoPlanResult buildAutoPlan(AutoPlanInput input) {
  final shareSum = input.meals.fold<double>(0, (s, m) => s + _mealShare[m]!);

  final taken = {for (final e in input.existing) (e.date, e.meal)};
  final slots = <(int, DateTime, MealType)>[
    for (final (i, d) in input.days.indexed)
      for (final m in input.meals)
        if (!taken.contains((dateOnly(d), m))) (i, dateOnly(d), m),
  ];

  // Recipes sorted by id so equal scores always break the same way.
  final pool = [...input.recipes]..sort((a, b) => a.id.compareTo(b.id));
  final poolById = {for (final r in pool) r.id: r};
  final kcalCache = <String, int?>{};
  int? kcalOf(Recipe r) => kcalCache.putIfAbsent(r.id, () => input.kcalPerServing(r));
  final costCache = <String, Money?>{};
  Money? costOf(Recipe r) => costCache.putIfAbsent(r.id, () => input.dishCostPerServing(r));

  // These read the ingredients of a dish every time, and the search asks many thousands of times.
  final proteinCache = <String, String?>{};
  String? proteinOf(Recipe r) =>
      proteinCache.containsKey(r.id) ? proteinCache[r.id] : proteinCache[r.id] = input.mainProtein(r);
  final needsSideCache = <String, bool>{};
  bool needsSideOf(Recipe r) => needsSideCache[r.id] ??= input.needsSide(r);
  final pairsCache = <(String, String), bool>{};
  bool pairsOf(Recipe main, Recipe second) => pairsCache[(main.id, second.id)] ??= input.pairs(main, second);

  final ingredientsCache = <String, Set<String>>{};
  Set<String> ingredientsOf(Recipe r) => ingredientsCache[r.id] ??= _ingredientIds(r);

  // Typical dish cost, to compare prices on one scale.
  final costs = [for (final r in pool) costOf(r)?.kopecks].whereType<int>().toList()..sort();
  final typicalCost = costs.isEmpty ? 1 : max(1, costs[costs.length ~/ 2]) * input.portions;

  double mealTarget(MealType meal) => input.dailyKcal * _mealShare[meal]! / shareSum;

  // Each dish gets its own fixed mood for the whole plan: the same in every pass.
  final moodRng = Random(input.variant * 7919 + 17);
  final mood = {for (final r in pool) r.id: moodRng.nextDouble() * _moodWeight};

  final previousCount = <String, int>{};
  for (final id in input.previous) {
    previousCount[id] = (previousCount[id] ?? 0) + 1;
  }

  final dishCache = <String, List<Recipe>>{};
  List<Recipe> dishesFor(MealType meal, bool weekend) => dishCache.putIfAbsent(
        '${meal.name}|$weekend',
        () => autoPlanDishes(meal, pool, weekend: weekend, hasProtein: input.hasProtein),
      );
  final companionCache = <String, List<Recipe>>{};
  List<Recipe> companionsFor(MealType meal, bool weekend) => companionCache.putIfAbsent(
        '${meal.name}|$weekend',
        () => autoPlanSideDishes(meal, pool, weekend: weekend, hasProtein: input.hasProtein),
      );
  bool wantsSide(Recipe r, MealType meal, bool weekend) =>
      _isMainMeal(meal) && needsSideOf(r) && companionsFor(meal, weekend).isNotEmpty;

  // Calories a day each planned day must reach: most of what its meals aim at.
  final floorByDay = <int, double>{};
  for (final (dayIndex, _, meal) in slots) {
    floorByDay[dayIndex] = (floorByDay[dayIndex] ?? 0) + _floorShare * mealTarget(meal);
  }

  // Dishes already in the plan. A day outside the planned days is far away, so it never repeats.
  final existingUses = <_Use>[];
  for (final e in input.existing) {
    final day = input.days.indexWhere((d) => dateOnly(d) == e.date);
    final r = poolById[e.recipeId];
    existingUses.add(_Use(
      id: e.recipeId,
      day: day < 0 ? -100 : day,
      protein: r == null ? null : proteinOf(r),
      ingredients: r == null ? const {} : ingredientsOf(r),
    ));
  }

  List<_Use> usesOf(List<_Pick> picks, {_Pick? skip}) {
    final out = [...existingUses];
    for (final p in picks) {
      if (identical(p, skip)) continue;
      for (final r in [p.main, ?p.side]) {
        out.add(_Use(
          id: r.id,
          day: p.dayIndex,
          protein: proteinOf(r),
          ingredients: ingredientsOf(r),
        ));
      }
    }
    return out;
  }

  /// Score of [r] for a slot (lower is better).
  double score(
    Recipe r,
    MealType meal,
    int dayIndex,
    bool weekend,
    double costWeight,
    List<_Use> uses,
    Set<String> bought,
    double noise,
  ) {
    final target = mealTarget(meal);
    final kcal = kcalOf(r);
    final double kcalErr;
    if (kcal == null) {
      kcalErr = 0.5;
    } else {
      // A main dish that will get a second dish is counted with it; too little is punished harder.
      final secondKcal = wantsSide(r, meal, weekend) ? _assumedSideKcal * input.portions : 0;
      final diff = (kcal * input.portions + secondKcal - target) / target;
      kcalErr = diff < 0 ? min(1.5, -diff * 1.5) : min(1.5, diff);
    }
    final overlapOn = costWeight > 0.1;
    final cost = costOf(r);
    var costTerm = cost == null ? 0.0 : (cost.kopecks * input.portions) / typicalCost;
    if (overlapOn) costTerm *= 1 - _packOverlapDiscount * _overlap(ingredientsOf(r), bought);
    final lateBreakfast =
        _isMainMeal(meal) && r.categories.contains(RecipeCategory.breakfast) ? _breakfastAtMainMealPenalty : 0.0;
    final protein = proteinOf(r);
    final sameProtein = protein != null &&
            uses.any((u) => u.protein == protein && (u.day - dayIndex).abs() < _noRepeatProteinDays)
        ? _proteinRepeatPenalty
        : 0.0;
    return kcalErr +
        costWeight * costTerm +
        _repeatTerm(r.id, dayIndex, uses, overlapOn ? 0.15 : 0.35) +
        sameProtein +
        lateBreakfast +
        (mood[r.id] ?? 0) +
        (previousCount.containsKey(r.id) ? _previousPenalty : 0.0) +
        noise;
  }

  /// The second dish for [main]: the one that brings a meal closest to its calories when
  /// the main needs one, or the nearest one when the main leaves the meal far below its target.
  Recipe? pickCompanion(
    Recipe main,
    MealType meal,
    bool weekend,
    int dayIndex,
    double costWeight,
    List<_Use> uses,
    Random rng,
  ) {
    if (!_isMainMeal(meal)) return null;
    final options = [
      for (final s in companionsFor(meal, weekend))
        if (s.id != main.id && pairsOf(main, s)) s,
    ];
    if (options.isEmpty) return null;
    final target = mealTarget(meal);
    final mainKcal = kcalOf(main);
    if (needsSideOf(main)) {
      final desired = ((target / input.portions) - (mainKcal ?? 0)).clamp(80, 300).toDouble();
      Recipe? best;
      var bestScore = double.infinity;
      for (final s in options) {
        final kcal = kcalOf(s);
        final kcalErr = kcal == null ? 0.5 : (kcal - desired).abs() / 300;
        final cost = costOf(s);
        final costTerm = cost == null ? 0.0 : (cost.kopecks * input.portions) / typicalCost;
        final sc = kcalErr +
            costWeight * costTerm +
            _repeatTerm(s.id, dayIndex, uses, costWeight > 0.1 ? 0.15 : 0.35) +
            rng.nextDouble() * _slotNoiseWeight;
        if (sc < bestScore) {
          bestScore = sc;
          best = s;
        }
      }
      return best;
    }
    if (mainKcal == null) return null;
    final mainTotal = mainKcal * input.portions;
    if (mainTotal >= _secondDishBelowShare * target) return null;
    Recipe? best;
    var bestDiff = (mainTotal - target).abs();
    for (final s in options) {
      final kcal = kcalOf(s);
      if (kcal == null) continue;
      final diff = ((mainKcal + kcal) * input.portions - target).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        best = s;
      }
    }
    return best;
  }

  double pickKcal(_Pick p) =>
      ((kcalOf(p.main) ?? 0) + (p.side == null ? 0 : (kcalOf(p.side!) ?? 0))) * input.portions.toDouble();

  double dayKcal(List<_Pick> picks, int day) {
    var sum = 0.0;
    for (final p in picks) {
      if (p.dayIndex == day) sum += pickKcal(p);
    }
    return sum;
  }

  /// Brings each day up to its floor: a second dish first, then a more caloric main dish.
  void restoreFloors(List<_Pick> chosen, double costWeight) {
    for (final day in floorByDay.keys) {
      final floor = floorByDay[day]!;
      if (dayKcal(chosen, day) >= floor) continue;
      final dayPicks = [for (final p in chosen) if (p.dayIndex == day) p];
      for (final p in dayPicks) {
        if (dayKcal(chosen, day) >= floor) break;
        if (!_isMainMeal(p.meal) || p.side != null) continue;
        final uses = usesOf(chosen, skip: p);
        Recipe? best;
        var bestKcal = 0;
        for (final s in companionsFor(p.meal, isWeekend(p.date))) {
          if (s.id == p.main.id || !pairsOf(p.main, s) || _repeatsNear(s.id, day, uses)) continue;
          final k = kcalOf(s) ?? 0;
          if (k > bestKcal) {
            bestKcal = k;
            best = s;
          }
        }
        p.side = best;
      }
      for (final p in dayPicks) {
        if (dayKcal(chosen, day) >= floor) break;
        final weekend = isWeekend(p.date);
        final uses = usesOf(chosen, skip: p);
        final currentKcal = kcalOf(p.main) ?? 0;
        Recipe? best;
        var bestScore = double.infinity;
        for (final r in dishesFor(p.meal, weekend)) {
          if (r.id == p.main.id || r.id == p.side?.id) continue;
          final k = kcalOf(r);
          if (k == null || k <= currentKcal || _repeatsNear(r.id, day, uses)) continue;
          final s = score(r, p.meal, day, weekend, costWeight, uses, _usedIngredients(uses), 0);
          if (s < bestScore) {
            bestScore = s;
            best = r;
          }
        }
        if (best != null) p.main = best;
      }
    }
  }

  /// One greedy pass; a bigger [costWeight] favours cheaper dishes over calories.
  List<_Pick> greedy(double costWeight) {
    final noise = Random(input.variant * 104729 + 31);
    final chosen = <_Pick>[];
    for (final (dayIndex, date, meal) in slots) {
      final weekend = isWeekend(date);
      final dishes = dishesFor(meal, weekend);
      final candidates = dishes.isNotEmpty ? dishes : pool;
      if (candidates.isEmpty) continue;
      final uses = usesOf(chosen);
      final bought = _usedIngredients(uses);
      Recipe? best;
      var bestScore = double.infinity;
      for (final r in candidates) {
        final s = score(r, meal, dayIndex, weekend, costWeight, uses, bought, noise.nextDouble() * _slotNoiseWeight);
        if (s < bestScore) {
          bestScore = s;
          best = r;
        }
      }
      final main = best!;
      final side = pickCompanion(main, meal, weekend, dayIndex, costWeight, uses, noise);
      chosen.add(_Pick(dayIndex, date, meal, main, side));
    }
    restoreFloors(chosen, costWeight);
    return chosen;
  }

  List<PlanEntry> toEntries(List<_Pick> chosen) => [
        for (final pick in chosen) ...[
          PlanEntry(date: pick.date, meal: pick.meal, recipeId: pick.main.id, portions: input.portions),
          if (pick.side != null)
            PlanEntry(date: pick.date, meal: pick.meal, recipeId: pick.side!.id, portions: input.portions),
        ],
      ];

  Money price(List<PlanEntry> entries) => input.purchaseCost([...input.existing, ...entries]);

  final budget = input.budget;
  // Calories first; only when the plan does not fit the budget, favour cheaper dishes more.
  var chosen = greedy(0.1);
  var total = price(toEntries(chosen));
  final starts = [chosen];
  if (budget != null) {
    for (final weight in const [0.45, 1.0, 2.0]) {
      if (total.kopecks <= budget.kopecks) break;
      final next = greedy(weight);
      final nextTotal = price(toEntries(next));
      starts.add(next);
      if (nextTotal.kopecks < total.kopecks) {
        chosen = next;
        total = nextTotal;
      }
    }
  }

  // Over the budget, or too much like the previous variant: search for a better plan, meal by
  // meal, while every day keeps its floor and no dish comes back within a few days.
  final overBudget = budget != null && total.kopecks > budget.kopecks;
  // Only a limit is broken: change just the meals that break it, the rest of the plan stays.
  var mendOnly = false;
  _Search search(List<_Pick> picks, [AutoPlanLimits limits = AutoPlanLimits.strict]) => _Search(
        input: input,
        limits: limits,
        picks: [for (final p in picks) _Pick(p.dayIndex, p.date, p.meal, p.main, p.side)],
        previousCount: previousCount,
        existingUses: existingUses,
        floorByDay: floorByDay,
        mainsOf: (p) {
          final dishes = dishesFor(p.meal, isWeekend(p.date));
          return dishes.isNotEmpty ? dishes : pool;
        },
        sidesOf: (p) => _isMainMeal(p.meal) ? companionsFor(p.meal, isWeekend(p.date)) : const [],
        kcalOf: kcalOf,
        priced: (r) => costOf(r) != null,
        mealTarget: mealTarget,
        mood: mood,
        qualityWorth: max(1, typicalCost * _qualityWorth),
        toEntries: toEntries,
        proteinOf: proteinOf,
        needsSide: needsSideOf,
        pairs: pairsOf,
        mendOnly: mendOnly,
      );

  final seed = input.variant * 31 + 5;
  final probe = search(chosen);
  if (overBudget || probe.lacksFresh > 0 || probe.penalty > 0) {
    mendOnly = !overBudget && probe.lacksFresh == 0;
    _Search? best;
    var annealedBest = false;
    if (overBudget && input.packNeeds != null) {
      // Packs disappear only when several meals change together: anneal from the greedy plan.
      final annealed = search(starts.first);
      if (annealed.anneal(seed)) {
        best = annealed;
        annealedBest = true;
      }
    }
    if (best == null) {
      // The plan made for calories and the cheapest greedy one lead to different local bests.
      for (final start in {chosen, starts.first}) {
        // Once a plan fits the budget there is nothing to gain from a second start.
        if (overBudget && best != null && best.overKopecks == 0) break;
        final s = search(start)..run(shake: overBudget, seed: seed);
        if (best == null || s.value < best.value) best = s;
      }
    }
    // A limit that no change of a single meal can mend (a small pool), or only by leaving the
    // budget, takes moves of several meals.
    final unsolved = best!.penalty > 0 || (!overBudget && best.overKopecks > 0);
    if (!annealedBest && unsolved && input.packNeeds != null) {
      final other = search(chosen);
      if (other.anneal(seed) && other.beats(best)) best = other;
    }
    chosen = best.picks;
    total = price(toEntries(chosen));
  }
  // The strict limits do not fit the budget: look again with looser ones, from the strict plan.
  if (budget != null && total.kopecks > budget.kopecks) {
    mendOnly = false;
    var soft = search(chosen, AutoPlanLimits.soft);
    if (input.packNeeds == null || !soft.anneal(seed)) {
      soft = search(chosen, AutoPlanLimits.soft)..run(shake: true, seed: seed);
    }
    final softTotal = price(toEntries(soft.picks));
    final gain = total.kopecks - max(softTotal.kopecks, budget.kopecks);
    if (softTotal.kopecks <= budget.kopecks || gain * 100 >= budget.kopecks * _softGainPercent) {
      chosen = soft.picks;
      total = softTotal;
    }
  }
  final entries = toEntries(chosen);

  // A dish without a price (or an unpriced shopping line) makes the total incomplete.
  final allEntries = [...input.existing, ...entries];
  final purchaseIncomplete = (input.hasUnpricedItems?.call(allEntries) ?? false) ||
      allEntries.any((e) {
        final r = poolById[e.recipeId];
        return r != null && costOf(r) == null;
      });

  // Average calories a day over the days that got dishes.
  final kcalByDay = <int, double>{};
  for (final pick in chosen) {
    kcalByDay[pick.dayIndex] = (kcalByDay[pick.dayIndex] ?? 0) + pickKcal(pick);
  }
  final avg = kcalByDay.isEmpty ? 0 : (kcalByDay.values.fold(0.0, (a, b) => a + b) / kcalByDay.length).round();

  return AutoPlanResult(
    entries: entries,
    purchaseTotal: total,
    budget: budget,
    avgKcalPerDay: avg,
    filledSlots: chosen.length,
    totalSlots: slots.length,
    purchaseIncomplete: purchaseIncomplete,
  );
}

/// One product in the basket of the search.
class _Bought {
  var milli = 0;
  var lines = 0;
}

/// A [PackNeed] tied to its place in the basket.
class _Need {
  _Need(this.bought, this.need);

  final _Bought bought;
  final PackNeed need;

  int cost(int milli, int lines) => lines == 0
      ? 0
      : max(need.minPacks, (milli + need.packMilli - 1) ~/ need.packMilli) * need.packKopecks;
}

/// What the search needs to know about a dish, read once.
class _Info {
  _Info({
    required this.kcal,
    required this.mood,
    required this.protein,
    required this.allowed,
    required this.needs,
    required this.starches,
    required int dayCount,
  }) : days = List<int>.filled(dayCount, 0);

  final int kcal;
  final double mood;
  final String? protein;

  /// How often the previous variant had it.
  final int allowed;
  final List<_Need> needs;

  /// Which of [autoPlanStarchProducts] the dish is made with (indexes).
  final List<int> starches;

  /// How often the dish is served on each planned day, entries already in the plan included.
  final List<int> days;

  /// How often the plan has it now.
  var count = 0;

  /// How often it was in the plan before.
  var existing = 0;

  /// Servings on [day] and on the days too close to it.
  int near(int day) {
    var sum = 0;
    for (var d = max(0, day - _noRepeatDays + 1); d < min(days.length, day + _noRepeatDays); d++) {
      sum += days[d];
    }
    return sum;
  }

  /// How many of [planned] new servings are above the weekly limit.
  int excess(int planned, int maxPerDish) => max(0, planned + existing - max(maxPerDish, existing));
}

/// Local search over a plan. Its value (lower is better) puts first the share of new dishes against
/// the previous variant, then the money over the budget and the weekly limits, then the quality of
/// the dishes.
class _Search {
  _Search({
    required this.input,
    required this.limits,
    required this.picks,
    required this.previousCount,
    required this.existingUses,
    required this.floorByDay,
    required this.mainsOf,
    required this.sidesOf,
    required this.kcalOf,
    required this.priced,
    required this.mealTarget,
    required this.mood,
    required this.qualityWorth,
    required this.toEntries,
    required this.proteinOf,
    required this.needsSide,
    required this.pairs,
    required this.mendOnly,
  }) {
    // Existing entries keep their own portions.
    for (final e in input.existing) {
      _buy(_needsOf(e), 1);
    }
    _countExisting();
    for (final p in picks) {
      _put(p);
    }
  }

  final AutoPlanInput input;
  final AutoPlanLimits limits;

  final List<_Pick> picks;
  final Map<String, int> previousCount;
  final List<_Use> existingUses;
  final Map<int, double> floorByDay;
  final List<Recipe> Function(_Pick) mainsOf;
  final List<Recipe> Function(_Pick) sidesOf;
  final int? Function(Recipe) kcalOf;
  final bool Function(Recipe) priced;
  final double Function(MealType) mealTarget;
  final Map<String, double> mood;
  final num qualityWorth;
  final List<PlanEntry> Function(List<_Pick>) toEntries;
  final String? Function(Recipe) proteinOf;
  final bool Function(Recipe) needsSide;
  final bool Function(Recipe, Recipe) pairs;

  /// Change a meal only when that mends a limit or adds a new dish, not for quality or money alone.
  final bool mendOnly;

  bool get _onlyMend => mendOnly || input.budget == null;

  // The shopping basket, kept up to date when [AutoPlanInput.packNeeds] is given.
  final _basket = <String, _Bought>{};
  final _infos = <String, _Info>{};
  var _packTotal = 0;
  var _slowEvaluations = 0;

  /// How many new dishes the plan has, and how many of them the previous variant did not have.
  var _fresh = 0;
  var _dishes = 0;

  /// Dishes made with each of [autoPlanStarchProducts], and how many are above the limit.
  final _starchCounts = List<int>.filled(autoPlanStarchProducts.length, 0);
  var _starchExcess = 0;

  /// Breaks of the 3-day rule and of the weekly limit of a dish that the new dishes make.
  var _ruleBreaks = 0;

  double get penalty => _starchExcess * _starchPenalty + _ruleBreaks * _ruleBreakPenalty;

  void _countExisting() {
    if (picks.isEmpty) return;
    final byId = {for (final r in input.recipes) r.id: r};
    for (final use in existingUses) {
      final r = byId[use.id];
      if (r == null) continue;
      final d = _info(r);
      d.existing++;
      if (use.day >= 0) d.days[use.day]++;
      _countStarch(d, 1);
    }
  }

  void _countStarch(_Info d, int sign) {
    for (final s in d.starches) {
      final before = _starchCounts[s];
      _starchCounts[s] = before + sign;
      _starchExcess += max(0, before + sign - limits.maxPerStarch) - max(0, before - limits.maxPerStarch);
    }
  }

  List<_Need> _needsOf(PlanEntry e) => [
        for (final n in input.packNeeds?.call(e) ?? const <PackNeed>[]) _Need(_basket.putIfAbsent(n.key, _Bought.new), n),
      ];

  _Info _info(Recipe r) => _infos[r.id] ??= _Info(
        kcal: (kcalOf(r) ?? 0) * input.portions,
        mood: mood[r.id] ?? 0,
        protein: proteinOf(r),
        allowed: previousCount[r.id] ?? 0,
        needs: _needsOf(PlanEntry(date: picks.first.date, meal: picks.first.meal, recipeId: r.id, portions: input.portions)),
        starches: [
          for (final (i, product) in autoPlanStarchProducts.indexed)
            if (r.ingredients.any((l) => l.ingredientId == product)) i,
        ],
        dayCount: input.days.length,
      );

  void _buy(List<_Need> needs, int sign) {
    for (final n in needs) {
      final b = n.bought;
      final milli = b.milli + sign * n.need.milli;
      final lines = b.lines + sign;
      _packTotal += n.cost(milli, lines) - n.cost(b.milli, b.lines);
      b.milli = milli;
      b.lines = lines;
    }
  }

  void _dish(_Info d, int sign, int day) {
    final before = d.count;
    d.count = before + sign;
    _ruleBreaks += d.excess(d.count, limits.maxPerDish) - d.excess(before, limits.maxPerDish);
    if (sign > 0) {
      _ruleBreaks += d.near(day);
      d.days[day]++;
    } else {
      d.days[day]--;
      _ruleBreaks -= d.near(day);
    }
    _countStarch(d, sign);
    _fresh += max(0, d.count - d.allowed) - max(0, before - d.allowed);
    _dishes += sign;
    _buy(d.needs, sign);
  }

  void _put(_Pick p) {
    final main = _info(p.main);
    _dish(main, 1, p.dayIndex);
    p.kcal = main.kcal;
    p.protein = main.protein;
    final side = p.side;
    if (side != null) {
      final second = _info(side);
      _dish(second, 1, p.dayIndex);
      p.kcal += second.kcal;
    }
  }

  void _take(_Pick p) {
    _dish(_info(p.main), -1, p.dayIndex);
    if (p.side != null) _dish(_info(p.side!), -1, p.dayIndex);
  }

  void _set(_Pick p, Recipe main, Recipe? side) {
    _take(p);
    p.main = main;
    p.side = side;
    _put(p);
  }

  /// How many more new dishes the plan needs to be a third different from the previous one.
  int get lacksFresh => previousCount.isEmpty ? 0 : max(0, (_dishes + 2) ~/ 3 - _fresh);

  int get _cost {
    if (input.packNeeds != null) return _packTotal;
    _slowEvaluations++;
    return input.purchaseCost([...input.existing, ...toEntries(picks)]).kopecks;
  }

  int get overKopecks => input.budget == null ? 0 : max(0, _cost - input.budget!.kopecks);

  double get _money => lacksFresh * 1e9 + overKopecks + penalty;

  /// Quality penalty of one meal against the rest of the plan.
  double _quality(_Pick p) {
    final main = _info(p.main);
    final previous = mendOnly ? _previousMendPenalty : _previousSearchPenalty;
    var sum = main.mood + (main.allowed > 0 ? previous : 0) + 0.6 * (main.count - 1);
    if (p.side != null) {
      final side = _info(p.side!);
      sum += side.mood + (side.allowed > 0 ? previous : 0) + 0.6 * (side.count - 1);
    }
    final share = p.kcal / mealTarget(p.meal);
    if (share < 0.6) sum += 2 * (0.6 - share);
    if (share > 1.15) sum += 2 * (share - 1.15);
    if (_isMainMeal(p.meal) && p.main.categories.contains(RecipeCategory.breakfast)) {
      sum += _breakfastAtMainMealPenalty;
    }
    final protein = p.protein;
    if (protein != null) {
      for (final other in picks) {
        if (!identical(other, p) &&
            (other.dayIndex - p.dayIndex).abs() < _noRepeatProteinDays &&
            other.protein == protein) {
          sum += _proteinRepeatPenalty;
          break;
        }
      }
    }
    return sum;
  }

  /// Value of the whole plan.
  double get value => _money + qualityWorth * picks.fold<double>(0, (s, p) => s + _quality(p));

  int _dayKcal(int day) {
    var sum = 0;
    for (final p in picks) {
      if (p.dayIndex == day) sum += p.kcal;
    }
    return sum;
  }

  /// The dishes [p] cannot take: they are served too close to its day, or often enough this week.
  Set<String> _blocked(_Pick p) {
    bool close(int day) => (day - p.dayIndex).abs() < _noRepeatDays;
    final out = <String>{};
    final uses = <String, int>{};
    void add(String id, int day) {
      final n = uses[id] = (uses[id] ?? 0) + 1;
      if (close(day) || n >= limits.maxPerDish) out.add(id);
    }

    for (final u in existingUses) {
      add(u.id, u.day);
    }
    for (final o in picks) {
      if (identical(o, p)) continue;
      add(o.main.id, o.dayIndex);
      final side = o.side;
      if (side != null) add(side.id, o.dayIndex);
    }
    return out;
  }

  /// The dishes [p] could have instead: another main dish, or another second dish.
  List<(Recipe, Recipe?)> _moves(_Pick p) {
    final main = p.main;
    final side = p.side;
    final blocked = _blocked(p);
    bool allowed(Recipe r, Recipe? current) => r.id == current?.id || (priced(r) && !blocked.contains(r.id));
    final allSeconds = sidesOf(p);
    final seconds = [
      for (final s in allSeconds)
        if (allowed(s, side)) s,
    ];
    bool fits(Recipe m, Recipe s) => s.id != m.id && pairs(m, s);
    // A main dish that is incomplete alone keeps a second dish.
    bool needs(Recipe m) => allSeconds.isNotEmpty && needsSide(m);

    // The second dishes that add the least to the shopping, for a new main dish without one.
    List<Recipe>? cheapest;
    List<Recipe> cheapSeconds() {
      if (cheapest != null) return cheapest!;
      if (input.packNeeds == null) return cheapest = seconds;
      _take(p);
      final base = _packTotal;
      final added = <String, int>{};
      for (final s in seconds) {
        final needs = _info(s).needs;
        _buy(needs, 1);
        added[s.id] = _packTotal - base;
        _buy(needs, -1);
      }
      _put(p);
      return cheapest = [...seconds]..sort((a, b) => added[a.id]!.compareTo(added[b.id]!));
    }

    final out = <(Recipe, Recipe?)>[
      if (side != null && !needs(main)) (main, null),
      for (final s in seconds)
        if (s.id != side?.id && fits(main, s)) (main, s),
    ];
    for (final m in mainsOf(p)) {
      if (m.id == main.id || m.id == side?.id || !allowed(m, main)) continue;
      final keeps = side != null && fits(m, side);
      if (needs(m)) {
        if (keeps) {
          out.add((m, side));
        } else {
          for (final s in cheapSeconds().where((s) => fits(m, s)).take(_newSecondsTried)) {
            out.add((m, s));
          }
        }
      } else {
        out.add((m, null));
        if (keeps) out.add((m, side));
      }
    }
    return out;
  }

  /// Puts the best dishes into [p] if they beat what is there. True when something changed.
  bool _improve(_Pick p) {
    final oldMain = p.main;
    final oldSide = p.side;
    final day = p.dayIndex;
    final floor = min(floorByDay[day] ?? 0, _dayKcal(day)) - 1e-9;
    final money = _money;
    final quality = _quality(p);
    // Without a budget only a lack of new dishes or a broken limit is a reason to change anything.
    final needsFresh = _onlyMend;
    var bestDelta = -1e-6;
    (Recipe, Recipe?)? best;
    final others = _dayKcal(day) - p.kcal;
    for (final (main, side) in _moves(p)) {
      if (input.packNeeds == null && _slowEvaluations >= _maxSlowEvaluations) break;
      if (others + _info(main).kcal + (side == null ? 0 : _info(side).kcal) < floor) continue;
      final lacked = lacksFresh;
      final penalised = penalty;
      _set(p, main, side);
      if (!needsFresh || lacksFresh < lacked || (lacksFresh == lacked && penalty < penalised)) {
        final qualityDelta = qualityWorth * (_quality(p) - quality);
        final delta = _money - money + qualityDelta;
        if (delta < bestDelta) {
          bestDelta = delta;
          best = (main, side);
        }
      }
      _set(p, oldMain, oldSide);
    }
    if (best == null) return false;
    _set(p, best.$1, best.$2);
    return true;
  }

  void _descend(List<_Pick> order) {
    var improved = true;
    while (improved) {
      improved = false;
      for (final p in order) {
        if (_onlyMend && lacksFresh == 0 && penalty == 0) return;
        if (_improve(p)) improved = true;
      }
    }
  }

  /// Simulated annealing over the whole plan. Unlike [_improve] it may put a dish into two days at
  /// once or swap meals, and accept a worse plan for a while, so that whole packs drop out. Keeps the
  /// best plan that holds the calorie floor, the new dishes and the dish limits, goes down from it and
  /// returns true. False when there is no such plan.
  bool anneal(int seed) {
    if (picks.isEmpty) return false;
    final rng = Random(seed);
    final slots = {for (final p in picks) (p.dayIndex, p.meal): p};
    final dayCount = input.days.length;
    final ids = Map<List<Recipe>, Set<String>>.identity();
    bool listed(List<Recipe> list, Recipe r) => ids.putIfAbsent(list, () => {for (final x in list) x.id}).contains(r.id);
    bool needs(_Pick p, Recipe main) => sidesOf(p).isNotEmpty && needsSide(main);

    /// Whether the rules of the meal allow these dishes in the slot of [p].
    bool fits(_Pick p, Recipe main, Recipe? side) {
      if (!listed(mainsOf(p), main) || !priced(main)) return false;
      if (side == null) return !needs(p, main);
      return side.id != main.id && listed(sidesOf(p), side) && priced(side) && pairs(main, side);
    }

    bool holds(_Pick p, String id) => p.main.id == id || p.side?.id == id;

    /// Servings of [d] on [day] and near it, not counting what [x] and [y] hold now.
    int nearOthers(_Info d, String id, int day, _Pick x, _Pick? y) {
      var n = d.near(day);
      if (holds(x, id) && (x.dayIndex - day).abs() < _noRepeatDays) n--;
      if (y != null && holds(y, id) && (y.dayIndex - day).abs() < _noRepeatDays) n--;
      return n;
    }

    /// Whether [r] may be served in [x] (and in [y], which is far enough from [x]).
    bool free(Recipe? r, _Pick x, [_Pick? y]) {
      if (r == null) return true;
      final d = _info(r);
      var used = d.count + d.existing;
      if (holds(x, r.id)) used--;
      if (y != null && holds(y, r.id)) used--;
      if (used + (y == null ? 1 : 2) > limits.maxPerDish) return false;
      if (nearOthers(d, r.id, x.dayIndex, x, y) > 0) return false;
      return y == null || nearOthers(d, r.id, y.dayIndex, x, y) == 0;
    }

    double deficit(int day) => max(0.0, (floorByDay[day] ?? 0) - _dayKcal(day));
    double money() => overKopecks + _annealFreshCost * lacksFresh + penalty;
    final qualityWeight = _annealQualityShare * qualityWorth;
    double cost(_Pick x, _Pick? y) {
      var sum = money() + _annealKcalCost * deficit(x.dayIndex) + qualityWeight * _quality(x);
      if (y != null) {
        if (y.dayIndex != x.dayIndex) sum += _annealKcalCost * deficit(y.dayIndex);
        sum += qualityWeight * _quality(y);
      }
      return sum;
    }

    List<(Recipe, Recipe?)>? best;
    var bestValue = double.infinity;
    var done = false;
    void keep() {
      if (lacksFresh > 0 || _ruleBreaks > 0) return;
      if (floorByDay.keys.any((day) => deficit(day) > 0)) return;
      final v = value;
      if (v >= bestValue) return;
      bestValue = v;
      best = [for (final p in picks) (p.main, p.side)];
      done = overKopecks == 0 && _starchExcess == 0;
    }

    var temperature = _annealStartTemperature;
    final cooling = pow(_annealEndTemperature / _annealStartTemperature, 1 / _annealMoves).toDouble();

    /// Puts the new dishes into [x] (and [y]); takes them back when the move is not accepted.
    void attempt(_Pick x, (Recipe, Recipe?) forX, [_Pick? y, (Recipe, Recipe?)? forY]) {
      final before = cost(x, y);
      final oldX = (x.main, x.side);
      final oldY = y == null ? null : (y.main, y.side);
      _set(x, forX.$1, forX.$2);
      if (y != null) _set(y, forY!.$1, forY.$2);
      final delta = cost(x, y) - before;
      if (delta <= 0 || rng.nextDouble() < exp(-delta / temperature)) {
        if (delta < 0 && money() <= bestValue) keep();
        return;
      }
      _set(x, oldX.$1, oldX.$2);
      if (y != null) _set(y, oldY!.$1, oldY.$2);
    }

    keep();
    for (var i = 0; i < _annealMoves && !done; i++) {
      temperature *= cooling;
      final x = picks[rng.nextInt(picks.length)];
      final mainMeal = _isMainMeal(x.meal);
      final kind = rng.nextDouble();
      if (kind < 0.2) {
        // Swap two meals.
        final meal = mainMeal ? (rng.nextBool() ? MealType.lunch : MealType.dinner) : x.meal;
        final y = slots[(rng.nextInt(dayCount), meal)];
        if (y == null || identical(x, y) || y.main.id == x.main.id) continue;
        if (!fits(x, y.main, y.side) || !fits(y, x.main, x.side)) continue;
        bool close(Recipe? r, _Pick to) => r != null && nearOthers(_info(r), r.id, to.dayIndex, x, y) > 0;
        if (close(y.main, x) || close(y.side, x) || close(x.main, y) || close(x.side, y)) continue;
        attempt(x, (y.main, y.side), y, (x.main, x.side));
        continue;
      }
      var main = x.main;
      var side = x.side;
      if (kind < 0.4) {
        // Copy another meal.
        final y = picks[rng.nextInt(picks.length)];
        main = y.main;
        side = y.side;
      } else if (mainMeal && kind < 0.55) {
        // Another side dish, or none.
        final sides = sidesOf(x);
        if (sides.isEmpty) continue;
        if (side != null && !needsSide(main) && rng.nextBool()) {
          side = null;
        } else {
          side = sides[rng.nextInt(sides.length)];
        }
      } else {
        final mains = mainsOf(x);
        main = mains[rng.nextInt(mains.length)];
        if (side != null && (!pairs(main, side) || (!needsSide(main) && rng.nextBool()))) side = null;
        if (side == null && needs(x, main)) {
          final sides = sidesOf(x);
          for (var t = 0; t < 8 && side == null; t++) {
            final s = sides[rng.nextInt(sides.length)];
            if (pairs(main, s)) side = s;
          }
        }
      }
      if (main.id == x.main.id && side?.id == x.side?.id) continue;
      if (!fits(x, main, side)) continue;
      if (rng.nextDouble() < _annealPairChance) {
        // The same dishes a few days apart, so that what is bought for one is used by the other.
        final later = x.dayIndex + _annealPairDays;
        final day = later < dayCount && (x.dayIndex < _annealPairDays || rng.nextBool())
            ? later
            : x.dayIndex - _annealPairDays;
        final meal = mainMeal && rng.nextInt(3) == 0
            ? (x.meal == MealType.lunch ? MealType.dinner : MealType.lunch)
            : x.meal;
        final y = slots[(day, meal)];
        if (y != null && fits(y, main, side)) {
          if (free(main, x, y) && free(side, x, y)) attempt(x, (main, side), y, (main, side));
          continue;
        }
      }
      if (free(main, x) && free(side, x)) attempt(x, (main, side));
    }

    final found = best;
    if (found == null) return false;
    for (final (i, p) in picks.indexed) {
      _set(p, found[i].$1, found[i].$2);
    }
    _descend([...picks]..shuffle(rng));
    return true;
  }

  /// Fewer broken limits first, then less money over the budget, then the value.
  bool beats(_Search other) {
    if (penalty != other.penalty) return penalty < other.penalty;
    if (overKopecks != other.overKopecks) return overKopecks < other.overKopecks;
    return value < other.value;
  }

  /// Goes down to a local best; with [shake], then changes a few meals at random and goes down
  /// again, keeping the result only when it is better.
  void run({required bool shake, required int seed}) {
    final rng = Random(seed);
    final order = [...picks]..shuffle(rng);
    _descend(order);
    if (!shake || input.packNeeds == null || picks.isEmpty) return;
    var bestValue = value;
    // Shaking is for money: a plan within the budget is good enough.
    for (var i = 0; i < _shakes && overKopecks > 0; i++) {
      final saved = [for (final p in picks) (p.main, p.side)];
      for (var n = 0; n < _shakeSize; n++) {
        final p = picks[rng.nextInt(picks.length)];
        final floor = min(floorByDay[p.dayIndex] ?? 0, _dayKcal(p.dayIndex)) - 1e-9;
        final moves = _moves(p);
        if (moves.isEmpty) continue;
        final (main, side) = moves[rng.nextInt(moves.length)];
        final old = (p.main, p.side);
        _set(p, main, side);
        if (_dayKcal(p.dayIndex) < floor) _set(p, old.$1, old.$2);
      }
      _descend(order);
      final next = value;
      if (next < bestValue - 1e-6) {
        bestValue = next;
      } else {
        for (final (j, p) in picks.indexed) {
          _set(p, saved[j].$1, saved[j].$2);
        }
      }
    }
  }
}
