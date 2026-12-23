import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/domain/copy_week.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';

// October 2026: the 5th is a Monday.
DateTime oct(int day) => DateTime.utc(2026, 10, day);

PlanEntry e(
  DateTime date,
  MealType meal,
  String recipe, {
  int portions = 2,
  String? batch,
  String? id,
}) =>
    PlanEntry(
      date: date,
      meal: meal,
      recipeId: recipe,
      portions: portions,
      batchId: batch,
      id: id,
    );

String show(PlanEntry x) =>
    '${x.date.day} ${x.meal.name} ${x.recipeId} ${x.portions}';

void main() {
  final plan = MealPlan([
    e(oct(5), MealType.breakfast, 'oat', portions: 2, id: 's1'),
    e(oct(6), MealType.lunch, 'borscht', portions: 4, id: 's2'),
    e(oct(7), MealType.dinner, 'pasta', portions: 3, id: 's3'),
    e(oct(12), MealType.lunch, 'soup', id: 't1'),
    e(oct(14), MealType.dinner, 'fish', id: 't2'),
  ]);

  group('fill empty and replace', () {
    test('fill empty puts dishes only into free slots and keeps the plan', () {
      final change = copyWeek(plan, oct(5), oct(14), WeekCopyMode.fillEmpty);
      expect(change.removed, isEmpty);
      // Wednesday dinner is taken by fish, so pasta is skipped.
      expect(change.added.map(show), ['12 breakfast oat 2', '13 lunch borscht 4']);
    });

    test('replace removes the target week and puts every dish', () {
      final change = copyWeek(plan, oct(5), oct(14), WeekCopyMode.replace);
      expect(change.removed.map((x) => x.id).toSet(), {'t1', 't2'});
      expect(change.added.map(show), [
        '12 breakfast oat 2',
        '13 lunch borscht 4',
        '14 dinner pasta 3',
      ]);
    });

    test('weekdays are kept', () {
      final change = copyWeek(plan, oct(5), oct(14), WeekCopyMode.replace);
      expect(change.added.map((x) => x.date), [oct(12), oct(13), oct(14)]);
      expect(change.added.map((x) => x.date.weekday), [1, 2, 3]);
    });

    test('the same week gives an empty change', () {
      expect(copyWeek(plan, oct(5), oct(11), WeekCopyMode.replace).isEmpty, isTrue);
    });

    test('an empty source gives nothing, even in replace mode', () {
      expect(copyWeek(plan, oct(19), oct(12), WeekCopyMode.replace).isEmpty, isTrue);
    });

    test('new ids differ from the source ids and from each other', () {
      final change = copyWeek(plan, oct(5), oct(19), WeekCopyMode.fillEmpty);
      final sourceIds = plan.entries.map((x) => x.id).toSet();
      expect(change.added, hasLength(3));
      expect(change.added.any((x) => sourceIds.contains(x.id)), isFalse);
      expect(change.added.map((x) => x.id).toSet(), hasLength(3));
    });
  });

  group('week borders and daylight saving', () {
    test('year border: week of 28 Dec goes to the week of 4 Jan', () {
      final yearPlan = MealPlan([
        e(DateTime.utc(2026, 12, 30), MealType.lunch, 'soup', id: 'y1'),
        e(DateTime.utc(2027, 1, 1), MealType.dinner, 'pie', id: 'y2'),
      ]);
      final change = copyWeek(
        yearPlan,
        DateTime.utc(2026, 12, 28),
        DateTime.utc(2027, 1, 5),
        WeekCopyMode.fillEmpty,
      );
      expect(change.added.map((x) => x.date), [
        DateTime.utc(2027, 1, 6),
        DateTime.utc(2027, 1, 8),
      ]);
    });

    test('DST week of March: dates are exact UTC midnights', () {
      final dst = MealPlan([
        e(DateTime.utc(2026, 3, 23), MealType.breakfast, 'a', id: 'm1'),
        e(DateTime.utc(2026, 3, 29), MealType.dinner, 'b', id: 'm2'),
      ]);
      final change = copyWeek(
        dst,
        DateTime.utc(2026, 3, 23),
        DateTime.utc(2026, 3, 30),
        WeekCopyMode.fillEmpty,
      );
      expect(change.added.map((x) => x.date), [
        DateTime.utc(2026, 3, 30),
        DateTime.utc(2026, 4, 5),
      ]);
    });

    test('DST week of October: dates are exact UTC midnights', () {
      final dst = MealPlan([
        e(DateTime.utc(2026, 10, 19), MealType.lunch, 'c', id: 'n1'),
        e(DateTime.utc(2026, 10, 25), MealType.dinner, 'd', id: 'n2'),
      ]);
      final change = copyWeek(
        dst,
        DateTime.utc(2026, 10, 19),
        DateTime.utc(2026, 10, 26),
        WeekCopyMode.fillEmpty,
      );
      expect(change.added.map((x) => x.date), [
        DateTime.utc(2026, 10, 26),
        DateTime.utc(2026, 11, 1),
      ]);
    });
  });

  group('batches', () {
    test('a batch copied to another week stays one cooking with a new id', () {
      final batchPlan = MealPlan([
        e(oct(5), MealType.lunch, 'stew', batch: 'stew@2026-10-5-lunch', id: 'b1'),
        e(oct(7), MealType.lunch, 'stew', batch: 'stew@2026-10-5-lunch', id: 'b2'),
      ]);
      final change = copyWeek(batchPlan, oct(5), oct(12), WeekCopyMode.fillEmpty);
      expect(change.added, hasLength(2));
      final batch = change.added.first.batchId;
      expect(batch, 'stew@2026-10-12-lunch');
      expect(batch, isNot('stew@2026-10-5-lunch'));
      expect(change.added.map((x) => x.batchId), [batch, batch]);
    });

    test('a batch crossing the week start keeps only the part inside the week', () {
      final batchPlan = MealPlan([
        e(oct(4), MealType.lunch, 'stew', batch: 'B', id: 'c0'), // Sunday before
        e(oct(5), MealType.lunch, 'stew', batch: 'B', id: 'c1'),
        e(oct(6), MealType.lunch, 'stew', batch: 'B', id: 'c2'),
      ]);
      final change = copyWeek(batchPlan, oct(5), oct(12), WeekCopyMode.fillEmpty);
      expect(change.added.map((x) => x.date), [oct(12), oct(13)]);
      expect(change.added.map((x) => x.batchId), [
        'stew@2026-10-12-lunch',
        'stew@2026-10-12-lunch',
      ]);
    });

    test('a batch cut by an occupied slot keeps the copied part linked only if 2+ remain', () {
      final batchPlan = MealPlan([
        e(oct(5), MealType.lunch, 'stew', batch: 'B', id: 'k1'),
        e(oct(7), MealType.lunch, 'stew', batch: 'B', id: 'k2'),
        e(oct(12), MealType.lunch, 'soup', id: 'k3'), // Monday lunch is taken
      ]);
      final change = copyWeek(batchPlan, oct(5), oct(12), WeekCopyMode.fillEmpty);
      expect(change.added.map(show), ['14 lunch stew 2']);
      expect(change.added.single.batchId, isNull);
    });

    test('a batch with one dish in the week becomes a plain dish', () {
      final batchPlan = MealPlan([
        e(oct(11), MealType.lunch, 'stew', batch: 'B', id: 'x1'), // Sunday
        e(oct(12), MealType.lunch, 'stew', batch: 'B', id: 'x2'),
      ]);
      final change = copyWeek(batchPlan, oct(5), oct(19), WeekCopyMode.fillEmpty);
      expect(change.added, hasLength(1));
      expect(change.added.single.batchId, isNull);
    });

    test('a batch id already used in the plan gets -2', () {
      final batchPlan = MealPlan([
        e(oct(5), MealType.lunch, 'stew', batch: 'B', id: 'b1'),
        e(oct(7), MealType.lunch, 'stew', batch: 'B', id: 'b2'),
        e(DateTime.utc(2026, 11, 2), MealType.lunch, 'stew',
            batch: 'stew@2026-10-12-lunch', id: 'z1'),
      ]);
      final change = copyWeek(batchPlan, oct(5), oct(12), WeekCopyMode.fillEmpty);
      expect(change.added.map((x) => x.batchId), [
        'stew@2026-10-12-lunch-2',
        'stew@2026-10-12-lunch-2',
      ]);
    });

    test('several dishes in one free slot are all put', () {
      final slotPlan = MealPlan([
        e(oct(5), MealType.lunch, 'soup', id: 'p1'),
        e(oct(5), MealType.lunch, 'salad', id: 'p2'),
      ]);
      final change = copyWeek(slotPlan, oct(5), oct(12), WeekCopyMode.fillEmpty);
      expect(change.added.map(show), ['12 lunch soup 2', '12 lunch salad 2']);
    });
  });
}
