import '../../../core/l10n/s_q1.dart';
import '../../../core/l10n/strings.dart';
import '../../recipes/domain/storage.dart';
import '../domain/batch_plan.dart';
import '../domain/meal_plan.dart';

/// The line of a portion that comes from an earlier cooking (not its cook day).
String batchFromText(BatchInfo info) {
  final left = info.daysLeft == 0 ? S.batchLastDay : S.batchLeft(daysText(info.daysLeft));
  return S.batchFromLine(dayMonth(info.cookDate), left);
}

const weekdaysShort = SQ1.weekdaysShort;

String weekdayFull(DateTime d) => SQ1.weekdaysFull[d.weekday - 1];

/// "14 жовтня"
String dayMonth(DateTime d) => '${d.day} ${SQ1.monthsGenitive[d.month - 1]}';

/// Title for the visible period: "14 жовтня 2026", "12–18 жовтня 2026",
/// "Жовтень 2026".
String rangeTitle(PlanPeriod period, DateRange r) {
  switch (period) {
    case PlanPeriod.day:
      return '${dayMonth(r.start)} ${r.start.year}';
    case PlanPeriod.week:
      if (r.start.month == r.end.month && r.start.year == r.end.year) {
        return '${r.start.day}–${r.end.day} ${SQ1.monthsGenitive[r.end.month - 1]} ${r.end.year}';
      }
      return '${dayMonth(r.start)} ${r.start.year} – ${dayMonth(r.end)} ${r.end.year}';
    case PlanPeriod.month:
      return '${SQ1.monthsNominative[r.start.month - 1]} ${r.start.year}';
  }
}

String mealLabel(MealType m) => switch (m) {
      MealType.breakfast => S.breakfast,
      MealType.lunch => S.lunch,
      MealType.dinner => S.dinner,
      MealType.snack => S.snack,
    };
