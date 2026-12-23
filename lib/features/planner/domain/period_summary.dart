import '../../../core/money/money.dart';
import '../../../core/money/money_format.dart';
import '../../prices/domain/price.dart';
import '../../recipes/domain/recipe.dart';
import '../../shopping/domain/shopping_list_builder.dart';
import 'batch_plan.dart';
import 'cost_calculator.dart';
import 'meal_plan.dart';

/// Two numbers for a period (day, week or month): what is eaten (used
/// quantities) and what is bought (whole packs).
class PeriodSummary {
  const PeriodSummary({
    required this.range,
    required this.dishCostTotal,
    required this.dishCostByDay,
    required this.purchaseTotal,
    required this.hasMissingPrices,
    this.incompleteDays = const {},
    this.worstConfidence,
    this.oldestObservedAt,
    this.sourceRefs = const {},
    this.pantryUsedCost = Money.zero,
    this.boughtDishCost,
    this.boughtPantryCost,
  });

  final DateRange range;

  /// Sum of dish costs (used quantity only).
  final Money dishCostTotal;

  /// Dish cost per date; every date of [range] is present (zero if empty).
  final Map<DateTime, Money> dishCostByDay;

  /// Cost of the shopping list for the whole period (whole packs).
  final Money purchaseTotal;

  /// True if some ingredient had no usable price, so totals are lower bounds.
  final bool hasMissingPrices;

  /// Days with at least one dish that has no full price.
  final Set<DateTime> incompleteDays;

  /// The part of [dishCostTotal] made of products that are at home.
  final Money pantryUsedCost;

  /// Dish cost of what is bought in the period (whole batches on their
  /// cooking day); null means the same as [dishCostTotal].
  final Money? boughtDishCost;

  /// Pantry part of [boughtDishCost]; null means the same as [pantryUsedCost].
  final Money? boughtPantryCost;

  /// Value of what stays after cooking: purchase minus the used part of what
  /// was bought (the dishes without the pantry products). Never negative.
  Money get leftoverValue {
    final dish = boughtDishCost ?? dishCostTotal;
    final pantry = boughtPantryCost ?? pantryUsedCost;
    final left = purchaseTotal.kopecks - (dish.kopecks - pantry.kopecks);
    return Money(left < 0 ? 0 : left);
  }

  /// Weakest confidence among the prices used; null if none was used.
  final Confidence? worstConfidence;

  /// Oldest observation date among the prices used; null if none was used.
  final DateTime? oldestObservedAt;

  /// Sources of the prices used (for example silpo.ua, демо).
  final Set<String> sourceRefs;
}

PeriodSummary summarizePeriod({
  required MealPlan plan,
  required DateRange range,
  required Map<String, Recipe> recipes,
  required CostCalculator calculator,
  required ShoppingListBuilder shoppingBuilder,
  required String cityId,
}) {
  final byDay = {for (final d in range.dates) d: Money.zero};
  var total = Money.zero;
  var atHome = Money.zero;
  var missing = false;
  final incomplete = <DateTime>{};
  Confidence? worst;
  DateTime? oldest;
  final sources = <String>{};

  for (final entry in plan.entriesIn(range)) {
    final recipe = recipes[entry.recipeId];
    if (recipe == null) continue;
    final cost = calculator.dishCost(
      recipe,
      portions: entry.portions,
      cityId: cityId,
    );
    // Each dish counts as it is shown, so the sums equal the shown rows.
    final shown = cost.totalUsed.asShown;
    total += shown;
    byDay[entry.date] = byDay[entry.date]! + shown;
    if (!cost.isComplete) incomplete.add(entry.date);
    atHome += calculator.usedCostOf(
      recipe,
      shoppingBuilder.pantry,
      portions: entry.portions,
      cityId: cityId,
    );
    // A product that is at home needs no price: it is not bought.
    if (cost.missingIngredientIds.difference(shoppingBuilder.pantry).isNotEmpty) missing = true;
    // A dish with lines that were not read makes the price incomplete too.
    if (cost.hasUnreadLines) missing = true;
    sources.addAll(cost.sourceRefs);
    final c = cost.worstConfidence;
    if (c != null && (worst == null || c.index < worst.index)) worst = c;
    final o = cost.oldestObservedAt;
    if (o != null && (oldest == null || o.isBefore(oldest))) oldest = o;
  }

  // What is bought: a batch is bought whole on its cooking day.
  var boughtDish = Money.zero;
  var boughtAtHome = Money.zero;
  for (final entry in entriesBoughtIn(plan, range)) {
    final recipe = recipes[entry.recipeId];
    if (recipe == null) continue;
    final cost = calculator.dishCost(recipe, portions: entry.portions, cityId: cityId);
    boughtDish += cost.totalUsed.asShown;
    boughtAtHome += calculator.usedCostOf(
      recipe,
      shoppingBuilder.pantry,
      portions: entry.portions,
      cityId: cityId,
    );
  }

  final list = shoppingBuilder.build(plan, cityId: cityId, range: range);
  return PeriodSummary(
    range: range,
    dishCostTotal: total,
    dishCostByDay: byDay,
    purchaseTotal: list.purchaseTotal,
    hasMissingPrices: missing || list.hasIssues,
    incompleteDays: incomplete,
    worstConfidence: worst,
    oldestObservedAt: oldest,
    sourceRefs: sources,
    pantryUsedCost: atHome,
    boughtDishCost: boughtDish,
    boughtPantryCost: boughtAtHome,
  );
}
