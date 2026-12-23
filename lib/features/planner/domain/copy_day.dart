import 'meal_plan.dart';

/// Ready-made sets of days a day's dishes can be copied to.
enum CopyScope {
  /// The other days of the same Monday to Sunday week.
  otherDaysOfWeek,

  /// The same weekday on every week of the month (for example every Monday).
  sameWeekdayOfMonth,

  /// Every other day of the month.
  otherDaysOfMonth,
}

/// The dates a copy goes to for [scope], never including [source].
List<DateTime> copyTargets(CopyScope scope, DateTime source) {
  final day = dateOnly(source);
  final range = switch (scope) {
    CopyScope.otherDaysOfWeek => DateRange.week(day),
    CopyScope.sameWeekdayOfMonth || CopyScope.otherDaysOfMonth => DateRange.month(day),
  };
  return [
    for (final d in range.dates)
      if (d != day && (scope != CopyScope.sameWeekdayOfMonth || d.weekday == day.weekday)) d,
  ];
}

/// The entries to add so that the dishes of [source] also appear on every day
/// of [targets]. Copying only adds: what is already planned stays, and a dish
/// that is already there for the same meal is not added a second time, so
/// copying twice does not double the plan.
List<PlanEntry> entriesToCopy(
  MealPlan plan,
  DateTime source,
  Iterable<DateTime> targets, {
  DateTime? notBefore,
}) {
  final from = dateOnly(source);
  final sourceEntries = plan.entriesOn(from);
  final seenTargets = <DateTime>{};
  final result = <PlanEntry>[];
  for (final raw in targets) {
    final target = dateOnly(raw);
    if (target == from || !seenTargets.add(target)) continue;
    // Days that have passed are never changed.
    if (notBefore != null && target.isBefore(notBefore)) continue;
    final existing = plan.entriesOn(target);
    for (final e in sourceEntries) {
      final already = existing.any((x) => x.meal == e.meal && x.recipeId == e.recipeId);
      if (already) continue;
      result.add(PlanEntry(date: target, meal: e.meal, recipeId: e.recipeId, portions: e.portions));
    }
  }
  return result;
}
