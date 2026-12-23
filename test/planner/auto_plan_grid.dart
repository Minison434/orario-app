// ignore_for_file: avoid_print
// Quality harness for the auto plan: runs the real public providers on the real
// seed data and prints numbers. Not a test itself; called from *_test.dart files.
// Uses only public providers, never the internals of auto_plan.dart.
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/nutrition/data/nutrition_providers.dart';
import 'package:my_app/features/planner/data/auto_plan_provider.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/auto_plan.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/portion/data/portion_providers.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One dish of a measured plan, sorted by date then meal.
class PlanRow {
  const PlanRow({
    required this.date,
    required this.meal,
    required this.recipeId,
    required this.title,
    required this.minutes,
    required this.servingKcal,
    required this.portions,
  });

  final DateTime date;
  final MealType meal;
  final String recipeId;
  final String title;
  final int minutes;

  /// Kcal of one serving of the dish at the dish's own servings.
  final int servingKcal;
  final int portions;
}

/// Quality numbers of one plan (one variant of one scenario).
class PlanStat {
  const PlanStat({
    required this.people,
    required this.budget,
    required this.start,
    required this.snacks,
    required this.restriction,
    required this.variant,
    required this.goal,
    required this.avgKcal,
    required this.daysBelow,
    required this.days,
    required this.purchaseKop,
    required this.overPct,
    required this.bf30,
    required this.bfTotal,
    required this.wd60,
    required this.wdTotal,
    required this.repeats,
    required this.products,
    required this.ms,
    required this.emptySlots,
    required this.newShare,
    required this.maxDish,
    required this.maxStarch,
    required this.rows,
  });

  final int people;

  /// Budget of the week in UAH; null when no budget is set.
  final int? budget;
  final DateTime start;
  final bool snacks;
  final String restriction;
  final int variant;

  /// Kcal a day the plan aims at.
  final int goal;

  /// Average kcal a day over the days of the plan (start .. Sunday).
  final double avgKcal;
  final int daysBelow;
  final int days;
  final int purchaseKop;

  /// Overspend in percent of the budget; 0 when within budget or no budget.
  final double overPct;
  final int bf30;
  final int bfTotal;
  final int wd60;
  final int wdTotal;

  /// Pairs of entries with the same recipe less than 3 days apart.
  final int repeats;

  /// Distinct ingredients in the shopping list of the plan.
  final int products;

  /// Time of the auto plan calculation in milliseconds.
  final int ms;
  final int emptySlots;

  /// Share of dishes not present in the plan of variant - 1; null for variant 0.
  final double? newShare;

  /// Largest number of dishes of the plan with the same recipe.
  final int maxDish;

  /// Largest number of dishes of the plan with one of the [_starchProducts].
  final int maxStarch;
  final List<PlanRow> rows;

  double get ratio => goal == 0 ? 0 : avgKcal / goal;
  bool get hasBudget => budget != null;
  bool get overBudget => overPct > 0;
  double get totalUah => purchaseKop / 100;
  List<String> get recipeIds => [for (final r in rows) r.recipeId];
}

const _starchProducts = ['potato', 'rice', 'buckwheat', 'pasta', 'millet', 'pearl_barley'];

final _baseCache = <PriceSourceType, SeedData>{};

/// Seed data is read once per price source; scenarios reuse it.
Future<SeedData> _baseSeed(PriceSourceType priceSource) async {
  final cached = _baseCache[priceSource];
  if (cached != null) return cached;
  final c = ProviderContainer(overrides: [
    appConfigProvider.overrideWithValue(AppConfig(flavor: Flavor.dev, priceSource: priceSource)),
  ]);
  final base = await c.read(baseSeedProvider.future);
  c.dispose();
  return _baseCache[priceSource] = base;
}

Set<Allergen> _allergens(String restriction) => switch (restriction) {
      'без ограничений' => <Allergen>{},
      'без лактозы' => <Allergen>{Allergen.lactose},
      'без глютена' => <Allergen>{Allergen.gluten},
      _ => throw ArgumentError('unknown restriction: $restriction'),
    };

Future<void> _awaitAll(ProviderContainer c) async {
  await c.read(seedDataProvider.future);
  await c.read(mealPlanProvider.future);
  await c.read(familyProvider.future);
  await c.read(portionProfileProvider.future);
  await c.read(foodPreferencesProvider.future);
  await c.read(calorieGoalProvider.future);
  await c.read(budgetProvider.future);
}

/// Measures one plan from the container, after the auto plan has been calculated.
PlanStat _measure(
  ProviderContainer c,
  AutoPlanResult result, {
  required int variant,
  required int people,
  required int? budget,
  required DateTime start,
  required bool snacks,
  required String restriction,
  required int ms,
  required List<String>? prevIds,
}) {
  final data = c.read(seedDataProvider).value!;
  final nutrition = c.read(nutritionCalculatorProvider)!;
  final prefs = c.read(foodPreferencesValueProvider);
  final goal = autoPlanDailyKcal(
    members: c.read(familySummaryProvider).members,
    personalGoal: c.read(effectiveCalorieGoalProvider),
    factor: prefs.goal.kcalFactor,
  );
  final range = DateRange.week(start);
  // The plan covers the days from the start to Sunday.
  final days = [for (final d in range.dates) if (!d.isBefore(start)) d];
  final dayKcal = List<int>.filled(days.length, 0);

  final rows = <PlanRow>[];
  for (final e in result.entries) {
    final r = data.recipesById[e.recipeId]!;
    final servingKcal = nutrition.recipe(r, portions: r.servings).perServingKcal;
    rows.add(PlanRow(
      date: e.date,
      meal: e.meal,
      recipeId: e.recipeId,
      title: r.title,
      minutes: r.minutes,
      servingKcal: servingKcal,
      portions: e.portions,
    ));
    dayKcal[e.date.difference(start).inDays] += servingKcal * e.portions;
  }
  rows.sort((a, b) {
    final byDate = a.date.compareTo(b.date);
    return byDate != 0 ? byDate : a.meal.index.compareTo(b.meal.index);
  });

  final totalKcal = dayKcal.fold<int>(0, (s, k) => s + k);
  final avgKcal = totalKcal / days.length;
  final daysBelow = dayKcal.where((k) => k < 0.8 * goal).length;

  final purchaseKop = result.purchaseTotal.kopecks;
  final budgetKop = result.budget?.kopecks;
  final overPct = budgetKop == null || budgetKop <= 0
      ? 0.0
      : max(0.0, (purchaseKop - budgetKop) / budgetKop * 100);

  var bf30 = 0;
  var bfTotal = 0;
  var wd60 = 0;
  var wdTotal = 0;
  for (final r in rows) {
    if (r.meal == MealType.breakfast) {
      bfTotal++;
      if (r.minutes > 30) bf30++;
    }
    final weekday = r.date.weekday <= DateTime.friday;
    if (weekday && (r.meal == MealType.lunch || r.meal == MealType.dinner)) {
      wdTotal++;
      if (r.minutes > 60) wd60++;
    }
  }

  var repeats = 0;
  for (var i = 0; i < rows.length; i++) {
    for (var j = i + 1; j < rows.length; j++) {
      if (rows[i].recipeId == rows[j].recipeId &&
          rows[j].date.difference(rows[i].date).inDays.abs() < 3) {
        repeats++;
      }
    }
  }

  final shopping = c.read(shoppingBuilderProvider)!.build(
        MealPlan(result.entries),
        cityId: c.read(selectedCityProvider).id,
        range: range,
      );
  final products = shopping.items.map((i) => i.ingredientId).toSet().length;

  double? newShare;
  if (prevIds != null && rows.isNotEmpty) {
    final prev = <String, int>{};
    for (final id in prevIds) {
      prev[id] = (prev[id] ?? 0) + 1;
    }
    final cur = <String, int>{};
    for (final r in rows) {
      cur[r.recipeId] = (cur[r.recipeId] ?? 0) + 1;
    }
    var fresh = 0;
    for (final entry in cur.entries) {
      fresh += max(0, entry.value - (prev[entry.key] ?? 0));
    }
    newShare = fresh / rows.length;
  }

  final dishCounts = <String, int>{};
  for (final r in rows) {
    dishCounts[r.recipeId] = (dishCounts[r.recipeId] ?? 0) + 1;
  }
  final maxDish = dishCounts.values.fold<int>(0, max);
  final maxStarch = _starchProducts
      .map((p) => rows
          .where((r) => data.recipesById[r.recipeId]!.ingredients.any((l) => l.ingredientId == p))
          .length)
      .fold<int>(0, max);

  return PlanStat(
    people: people,
    budget: budget,
    start: start,
    snacks: snacks,
    restriction: restriction,
    variant: variant,
    goal: goal,
    avgKcal: avgKcal,
    daysBelow: daysBelow,
    days: days.length,
    purchaseKop: purchaseKop,
    overPct: overPct,
    bf30: bf30,
    bfTotal: bfTotal,
    wd60: wd60,
    wdTotal: wdTotal,
    repeats: repeats,
    products: products,
    ms: ms,
    emptySlots: result.totalSlots - result.filledSlots,
    newShare: newShare,
    maxDish: maxDish,
    maxStarch: maxStarch,
    rows: rows,
  );
}

/// One scenario: one container, the variants read one after another.
Future<List<PlanStat>> _runScenario({
  required SeedData base,
  required int people,
  required int? budget,
  required DateTime start,
  required bool snacks,
  required String restriction,
  required List<int> variants,
  required PriceSourceType priceSource,
}) async {
  SharedPreferences.setMockInitialValues({});
  final c = ProviderContainer(overrides: [
    appConfigProvider.overrideWithValue(AppConfig(flavor: Flavor.dev, priceSource: priceSource)),
    todayProvider.overrideWithValue(start),
    baseSeedProvider.overrideWith((ref) async => base),
  ]);
  try {
    await _awaitAll(c);

    final family = c.read(familyProvider.notifier);
    // people 0: no family at all, so 2 portions a dish and the personal calorie goal.
    if (people >= 1) {
      await family.add(FamilyMember.of('self', MemberType.adult).copyWith(isSelf: true));
    }
    if (people >= 2) {
      await family.add(FamilyMember.of('adult2', MemberType.adult));
    }
    if (people == 4) {
      await family.add(FamilyMember.of('child1', MemberType.child));
      await family.add(FamilyMember.of('child2', MemberType.child));
    }
    if (budget != null) {
      await c.read(budgetProvider.notifier).set(PlanPeriod.week, Money.uah(budget));
    }
    await c.read(foodPreferencesProvider.notifier).save(FoodPreferences.defaults.copyWith(
          snacks: snacks,
          allergens: _allergens(restriction),
        ));
    await _awaitAll(c);

    // A variant > 0 is compared with variant - 1, so that one is always calculated first.
    final order = <int>{
      for (final v in variants) ...[if (v > 0) v - 1, v],
    }.toList()
      ..sort();
    final measured = <int, PlanStat>{};
    for (final v in order) {
      final sw = Stopwatch()..start();
      c.listen(autoPlanProvider(v), (_, _) {});
      final outcome = c.read(autoPlanProvider(v));
      sw.stop();
      final result = outcome.result;
      if (result == null) {
        throw StateError('auto plan $v has no result: ${outcome.problem} '
            '(people $people, budget $budget, start $start, snacks $snacks, $restriction)');
      }
      measured[v] = _measure(
        c,
        result,
        variant: v,
        people: people,
        budget: budget,
        start: start,
        snacks: snacks,
        restriction: restriction,
        ms: sw.elapsedMilliseconds,
        prevIds: v > 0 ? measured[v - 1]?.recipeIds : null,
      );
    }
    return [for (final v in variants) measured[v]!];
  } finally {
    c.dispose();
  }
}

/// Runs every combination of the given parameters and returns one stat per plan.
Future<List<PlanStat>> runGrid({
  required List<int> people,
  required List<int?> budgets,
  required List<DateTime> starts,
  required List<bool> snacks,
  required List<int> variants,
  required List<String> restrictions,
  PriceSourceType priceSource = PriceSourceType.manualCsv,
}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final base = await _baseSeed(priceSource);
  final out = <PlanStat>[];
  for (final p in people) {
    for (final b in budgets) {
      for (final s in starts) {
        for (final sn in snacks) {
          for (final r in restrictions) {
            out.addAll(await _runScenario(
              base: base,
              people: p,
              budget: b,
              start: s,
              snacks: sn,
              restriction: r,
              variants: variants,
              priceSource: priceSource,
            ));
          }
        }
      }
    }
  }
  return out;
}

String _day(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

String _budgetLabel(int? b) => b == null ? 'none' : '$b';

String _pct(num part, num whole) => whole == 0 ? '-' : '${(part / whole * 100).toStringAsFixed(0)}%';

double _mean(Iterable<num> xs) {
  final l = xs.toList();
  return l.isEmpty ? 0 : l.fold<double>(0, (s, x) => s + x) / l.length;
}

String _aggLine(String label, List<PlanStat> g) {
  final ratio = _mean(g.map((s) => s.ratio));
  final dayTotal = g.fold<int>(0, (a, s) => a + s.days);
  final dayBelow = g.fold<int>(0, (a, s) => a + s.daysBelow);
  final withBudget = g.where((s) => s.hasBudget).toList();
  final over = withBudget.where((s) => s.overBudget).toList();
  final overAvg = _mean(over.map((s) => s.overPct));
  final bf30 = g.fold<int>(0, (a, s) => a + s.bf30);
  final bfTotal = g.fold<int>(0, (a, s) => a + s.bfTotal);
  final wd60 = g.fold<int>(0, (a, s) => a + s.wd60);
  final wdTotal = g.fold<int>(0, (a, s) => a + s.wdTotal);
  final shares = g.map((s) => s.newShare).whereType<double>().toList();
  final msList = g.map((s) => s.ms).toList();
  final msAvg = _mean(msList);
  final msMax = msList.isEmpty ? 0 : msList.reduce(max);
  final newShareText = shares.isEmpty
      ? '-'
      : 'avg ${_pct(_mean(shares), 1)} min ${_pct(shares.reduce(min), 1)} (n=${shares.length})';
  return 'Q|$label'
      '|plans=${g.length}'
      '|ratio=${ratio.toStringAsFixed(2)}'
      '|below80=${_pct(dayBelow, dayTotal)}'
      '|overBudget=${_pct(over.length, withBudget.length)} of ${withBudget.length}'
      '|overPctAvg=${over.isEmpty ? '-' : overAvg.toStringAsFixed(1)}'
      '|bf30=$bf30/$bfTotal'
      '|wd60=$wd60/$wdTotal'
      '|repeats=${_mean(g.map((s) => s.repeats)).toStringAsFixed(1)}'
      '|products=${_mean(g.map((s) => s.products)).toStringAsFixed(1)}'
      '|ms avg=${msAvg.toStringAsFixed(0)} max=$msMax'
      '|newShare=$newShareText'
      '|empty=${_mean(g.map((s) => s.emptySlots)).toStringAsFixed(1)}'
      '|avgUah=${_mean(g.map((s) => s.totalUah)).toStringAsFixed(0)}'
      '|overAll=${withBudget.isEmpty ? '-' : _mean(withBudget.map((s) => s.overPct)).toStringAsFixed(1)}'
      '|maxDish=${g.map((s) => s.maxDish).fold<int>(0, max)}'
      '|maxStarch=${g.map((s) => s.maxStarch).fold<int>(0, max)}'
      '|starch>5=${g.where((s) => s.maxStarch > 5).length}'
      '|dish>2=${g.where((s) => s.maxDish > 2).length}';
}

/// Lines with prefix 'Q|': the total, then one line per people x budget group.
String summaryTable(List<PlanStat> stats) {
  final groups = <String, List<PlanStat>>{};
  for (final s in stats) {
    groups.putIfAbsent('people=${s.people} budget=${_budgetLabel(s.budget)}', () => []).add(s);
  }
  return [
    _aggLine('ALL', stats),
    for (final e in groups.entries) _aggLine(e.key, e.value),
  ].join('\n');
}

/// One line per plan: 'P|people;budget;start;snacks;restriction;variant|ratio|daysBelow|days|total|overPct|bf30|wd60'.
List<String> planLines(List<PlanStat> stats) => [
      for (final s in stats)
        'P|${s.people};${_budgetLabel(s.budget)};${_day(s.start)};${s.snacks};${s.restriction};${s.variant}'
            '|${s.ratio.toStringAsFixed(2)}'
            '|${s.daysBelow}'
            '|${s.days}'
            '|${s.totalUah.toStringAsFixed(2)}'
            '|${s.overPct.toStringAsFixed(1)}'
            '|${s.bf30}/${s.bfTotal}'
            '|${s.wd60}/${s.wdTotal}',
    ];

/// Three sample menus for Monday, variant 0, no snacks, with the dish list.
Future<List<String>> sampleMenus({PriceSourceType priceSource = PriceSourceType.manualCsv}) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final base = await _baseSeed(priceSource);
  final start = DateTime.utc(2026, 12, 21);
  final menus = <(String, int, int?, String)>[
    ('чел1_1000', 1, 1000, 'без ограничений'),
    ('чел4_2000', 4, 2000, 'без ограничений'),
    ('чел1_без_лактозы_1500', 1, 1500, 'без лактозы'),
  ];
  final lines = <String>[];
  for (final (name, people, budget, restriction) in menus) {
    final stat = (await _runScenario(
      base: base,
      people: people,
      budget: budget,
      start: start,
      snacks: false,
      restriction: restriction,
      variants: const [0],
      priceSource: priceSource,
    ))
        .single;
    for (final r in stat.rows) {
      lines.add('M|$name|${_day(r.date)}|${r.meal.name}|${r.title}|${r.minutes} хв|${r.servingKcal} ккал');
    }
    final budgetText = budget == null ? 'без бюджета' : '$budget грн';
    lines.add('M|$name|итого: покупка ${stat.totalUah.toStringAsFixed(2)} грн, бюджет $budgetText, '
        'средние ккал ${stat.avgKcal.round()}/цель ${stat.goal}');
  }
  return lines;
}

/// Full grid: people x budgets x starts x snacks x variants x restrictions, printed.
Future<void> runFullReport({PriceSourceType priceSource = PriceSourceType.manualCsv}) async {
  final stats = await runGrid(
    people: const [1, 2, 4],
    budgets: const [null, 1000, 2000, 4000],
    starts: [DateTime.utc(2026, 12, 21), DateTime.utc(2026, 12, 22)],
    snacks: const [false, true],
    variants: const [0, 1, 2, 3, 4],
    restrictions: const ['без ограничений', 'без лактозы', 'без глютена'],
    priceSource: priceSource,
  );
  print(summaryTable(stats));
  for (final line in planLines(stats)) {
    print(line);
  }
  for (final line in await sampleMenus(priceSource: priceSource)) {
    print(line);
  }
}
