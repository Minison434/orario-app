import 'entry_id.dart';

enum MealType { breakfast, lunch, dinner, snack }

/// Which span the user is looking at or planning.
enum PlanPeriod { day, week, month }

/// Calendar date without time. UTC is used only to avoid daylight saving
/// shifts when counting days; it is never shown to the user.
DateTime dateOnly(DateTime d) => DateTime.utc(d.year, d.month, d.day);

/// Inclusive range of calendar dates.
class DateRange {
  DateRange(DateTime start, DateTime end)
      : start = dateOnly(start),
        end = dateOnly(end) {
    if (this.end.isBefore(this.start)) {
      throw ArgumentError('Range end is before start');
    }
  }

  DateRange.day(DateTime day) : this(day, day);

  /// Monday to Sunday week that contains [anchor].
  factory DateRange.week(DateTime anchor) {
    final d = dateOnly(anchor);
    final monday = DateTime.utc(d.year, d.month, d.day - (d.weekday - 1));
    return DateRange(monday, DateTime.utc(monday.year, monday.month, monday.day + 6));
  }

  /// Whole calendar month that contains [anchor].
  factory DateRange.month(DateTime anchor) {
    final d = dateOnly(anchor);
    return DateRange(
      DateTime.utc(d.year, d.month, 1),
      DateTime.utc(d.year, d.month + 1, 0),
    );
  }

  factory DateRange.forPeriod(PlanPeriod period, DateTime anchor) =>
      switch (period) {
        PlanPeriod.day => DateRange.day(anchor),
        PlanPeriod.week => DateRange.week(anchor),
        PlanPeriod.month => DateRange.month(anchor),
      };

  final DateTime start;
  final DateTime end;

  int get days => end.difference(start).inDays + 1;

  bool contains(DateTime d) {
    final x = dateOnly(d);
    return !x.isBefore(start) && !x.isAfter(end);
  }

  Iterable<DateTime> get dates sync* {
    for (var i = 0; i < days; i++) {
      yield DateTime.utc(start.year, start.month, start.day + i);
    }
  }

  @override
  bool operator ==(Object other) =>
      other is DateRange && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(start, end);

  @override
  String toString() => 'DateRange($start..$end)';
}

/// One chosen dish on a given date.
class PlanEntry {
  PlanEntry({
    required DateTime date,
    required this.meal,
    required this.recipeId,
    required this.portions,
    this.batchId,
    String? id,
  })  : date = dateOnly(date),
        id = id ?? newEntryId(),
        assert(portions > 0),
        assert(id == null || isValidEntryId(id));

  /// Stable identity: the same entry keeps it when its portions change and
  /// when it is saved and loaded. Operations find an entry by it.
  final String id;

  /// Calendar date (normalized to date only).
  final DateTime date;
  final MealType meal;
  final String recipeId;
  final int portions;

  /// Shared by the entries of one cooking (see [batch_plan.dart]); null for a
  /// dish that is cooked for one day.
  final String? batchId;

  PlanEntry copyWith({int? portions}) => PlanEntry(
        date: date,
        meal: meal,
        recipeId: recipeId,
        portions: portions ?? this.portions,
        batchId: batchId,
        id: id,
      );
}

/// All planned dishes. One plan covers any span: a day, a week, a month.
class MealPlan {
  const MealPlan(this.entries);

  final List<PlanEntry> entries;

  /// Entries inside [range], ordered by date then meal type.
  List<PlanEntry> entriesIn(DateRange range) {
    final result = entries.where((e) => range.contains(e.date)).toList()
      ..sort((a, b) {
        final byDate = a.date.compareTo(b.date);
        return byDate != 0 ? byDate : a.meal.index.compareTo(b.meal.index);
      });
    return result;
  }

  /// Entries of one day, ordered by meal type.
  List<PlanEntry> entriesOn(DateTime day) => entriesIn(DateRange.day(day));
}
