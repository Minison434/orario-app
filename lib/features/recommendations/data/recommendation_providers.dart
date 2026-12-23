import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../planner/data/planner_providers.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../recipes/data/seed_repository.dart';
import '../domain/leftover_recommender.dart';

/// The span of the plan from this week on: from its first planned day on or after
/// the Monday of [today]'s week to its last planned day. Entries of earlier weeks
/// are ignored, they are already past. Capped at [maxDays] days from the first
/// day so one far-away entry cannot make everything "bought".
/// Null when nothing is planned from this week on.
DateRange? planSpan(MealPlan plan, {required DateTime today, int maxDays = 62}) {
  final monday = DateRange.week(today).start;
  final dates = [for (final e in plan.entries) if (!e.date.isBefore(monday)) e.date];
  if (dates.isEmpty) return null;
  var first = dates.first;
  var last = first;
  for (final d in dates) {
    if (d.isBefore(first)) first = d;
    if (d.isAfter(last)) last = d;
  }
  final cap = DateTime.utc(first.year, first.month, first.day + maxDays - 1);
  return DateRange(first, last.isAfter(cap) ? cap : last);
}

/// How many leftover suggestions are shown on the screens.
const maxLeftoverSuggestions = 5;

/// Dishes that can be cooked from what stays after shopping for the WHOLE
/// plan, not only for the day, week or month on screen: a leftover is a
/// leftover whichever basket is open. Each leftover is good until the
/// purchase day plus its shelf life, so a dish can be planned for any day
/// before its leftovers spoil. Empty while data loads or when nothing stays.
final recommendationsProvider = Provider<List<Suggestion>>((ref) {
  final data = ref.watch(seedDataProvider).value;
  final plan = ref.watch(mealPlanProvider).value;
  final builder = ref.watch(shoppingBuilderProvider);
  final fits = ref.watch(recipeAutoFitProvider);
  if (data == null || plan == null || builder == null) return const [];

  final today = ref.watch(todayProvider);
  final span = planSpan(plan, today: today);
  if (span == null) return const [];
  final cityId = ref.watch(selectedCityProvider).id;
  final list = builder.build(plan, cityId: cityId, range: span);
  final planned = plan.entriesIn(span).map((e) => e.recipeId).toSet();

  return LeftoverRecommender(
    priceBook: ref.watch(priceBookProvider),
    ingredients: data.ingredients,
    pantry: builder.pantry,
  ).recommend(
    list: list,
    recipes: [for (final r in data.recipes) if (fits(r)) r],
    cityId: cityId,
    excludeRecipeIds: planned,
    purchaseDate: span.start,
    today: today,
  );
});
