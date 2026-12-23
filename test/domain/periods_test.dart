import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/period_summary.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';

import 'fixtures.dart';

DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

final _prices = [
  price('beet', const Money.uah(20), Quantity.of(1, Unit.kg)),
  price('onion', const Money.uah(15), Quantity.of(1, Unit.kg)),
  price('oil', const Money.uah(70), Quantity.of(1, Unit.l)),
  price('egg', const Money.uah(60), Quantity.of(10, Unit.pcs)),
];

final _book = PriceBook(_prices);
final _calc = CostCalculator(priceBook: _book, ingredients: ingredients);
final _shop = ShoppingListBuilder(
  priceBook: _book,
  ingredients: ingredients,
  recipes: recipes,
);

PeriodSummary summary(MealPlan p, DateRange r) => summarizePeriod(
      plan: p,
      range: r,
      recipes: recipes,
      calculator: _calc,
      shoppingBuilder: _shop,
      cityId: kyiv,
    );

void main() {
  group('DateRange', () {
    test('day, week (Monday to Sunday) and month', () {
      final day = DateRange.day(DateTime(2026, 10, 14, 15, 30));
      expect(day.days, 1);
      expect(day.start, d(2026, 10, 14));

      final week = DateRange.week(d(2026, 10, 14)); // Wednesday
      expect(week.start, d(2026, 10, 12));
      expect(week.end, d(2026, 10, 18));
      expect(week.days, 7);

      final sunday = DateRange.week(d(2026, 10, 18));
      expect(sunday.start, d(2026, 10, 12));

      final month = DateRange.month(d(2026, 10, 14));
      expect(month.start, d(2026, 10, 1));
      expect(month.end, d(2026, 10, 31));
      expect(month.days, 31);
    });

    test('month lengths: 28, 29, 30 and 31 days', () {
      expect(DateRange.month(d(2027, 2, 10)).days, 28);
      expect(DateRange.month(d(2028, 2, 10)).days, 29); // leap year
      expect(DateRange.month(d(2026, 11, 10)).days, 30);
      expect(DateRange.month(d(2026, 12, 31)).end, d(2026, 12, 31));
    });

    test('week can cross month and year boundaries', () {
      final w = DateRange.week(d(2026, 12, 31)); // Thursday
      expect(w.start, d(2026, 12, 28));
      expect(w.end, d(2027, 1, 3));
      expect(w.dates.length, 7);
    });

    test('contains ignores the time of day and is inclusive', () {
      final r = DateRange(d(2026, 10, 12), d(2026, 10, 18));
      expect(r.contains(DateTime(2026, 10, 12, 0, 0)), isTrue);
      expect(r.contains(DateTime(2026, 10, 18, 23, 59)), isTrue);
      expect(r.contains(d(2026, 10, 19)), isFalse);
      expect(r.contains(d(2026, 10, 11)), isFalse);
    });

    test('rejects a reversed range', () {
      expect(() => DateRange(d(2026, 10, 2), d(2026, 10, 1)), throwsArgumentError);
    });

    test('forPeriod picks the right span', () {
      final a = d(2026, 10, 14);
      expect(DateRange.forPeriod(PlanPeriod.day, a).days, 1);
      expect(DateRange.forPeriod(PlanPeriod.week, a).days, 7);
      expect(DateRange.forPeriod(PlanPeriod.month, a).days, 31);
    });
  });

  group('MealPlan', () {
    final p = plan([
      entry('omelette', 2, day: 1, meal: MealType.dinner),
      entry('borscht', 4, day: 1, meal: MealType.breakfast),
      entry('borscht', 4, day: 8),
    ]);

    test('entriesOn returns one day ordered by meal', () {
      final day = p.entriesOn(d(2026, 10, 13));
      expect(day.map((e) => e.recipeId), ['borscht', 'omelette']);
    });

    test('entriesIn separates weeks', () {
      expect(p.entriesIn(DateRange.week(d(2026, 10, 12))), hasLength(2));
      expect(p.entriesIn(DateRange.week(d(2026, 10, 20))), hasLength(1));
      expect(p.entriesIn(DateRange.month(d(2026, 10, 1))), hasLength(3));
    });

    test('entry date is normalized to a date', () {
      final e = PlanEntry(
        date: DateTime(2026, 10, 12, 18, 45),
        meal: MealType.dinner,
        recipeId: 'borscht',
        portions: 1,
      );
      expect(e.date, d(2026, 10, 12));
    });
  });

  group('summary by period', () {
    // Week 1: borscht x4 (Mon), omelette x2 (Tue). Week 2: borscht x4 (Tue).
    final p = plan([
      entry('borscht', 4),
      entry('omelette', 2, day: 1),
      entry('borscht', 4, day: 8),
    ]);
    final week1 = DateRange.week(d(2026, 10, 12));
    final week2 = DateRange.week(d(2026, 10, 19));
    final month = DateRange.month(d(2026, 10, 1));

    test('one day', () {
      final s = summary(p, DateRange.day(d(2026, 10, 12)));
      // beet 600 g = 12.00, onion 150 g = 2.25, oil 30 ml = 2.10. Each dish is
      // summed as shown (whole hryvnias): 12.00 + 2.00 + 2.00.
      expect(s.dishCostTotal, const Money(1200 + 200 + 200));
      // whole packs: 20 + 15 + 70
      expect(s.purchaseTotal, const Money.uah(105));
      expect(s.dishCostByDay.keys, [d(2026, 10, 12)]);
    });

    test('dishes + leftovers = purchase, leftovers never negative', () {
      final s = summary(p, week1);
      expect(s.dishCostTotal + s.leftoverValue, s.purchaseTotal);
      expect(s.leftoverValue.kopecks, greaterThan(0));
      final empty = summary(p, DateRange.day(d(2026, 10, 14)));
      expect(empty.leftoverValue, Money.zero);
    });

    test('empty day is zero', () {
      final s = summary(p, DateRange.day(d(2026, 10, 14)));
      expect(s.dishCostTotal, Money.zero);
      expect(s.purchaseTotal, Money.zero);
      expect(s.hasMissingPrices, isFalse);
    });

    test('daily costs add up to the period total', () {
      final s = summary(p, week1);
      expect(s.dishCostByDay.length, 7);
      final sum = s.dishCostByDay.values.fold(Money.zero, (a, b) => a + b);
      expect(sum, s.dishCostTotal);
      expect(s.dishCostByDay[d(2026, 10, 14)], Money.zero);
    });

    test('month dish cost equals the sum of its weeks', () {
      final w1 = summary(p, week1).dishCostTotal;
      final w2 = summary(p, week2).dishCostTotal;
      final m = summary(p, month);
      expect(m.dishCostTotal, w1 + w2);
      expect(m.dishCostByDay.length, 31);
    });

    test('month list rounds packs once, so it can cost less than the weeks', () {
      // Beet: 600 g per week, 2 weeks = 1200 g -> 2 packs either way.
      // Onion: 150+250 g in week 1, 150 g in week 2: weeks 1+1 packs, month 1.
      final weeks = summary(p, week1).purchaseTotal + summary(p, week2).purchaseTotal;
      final m = summary(p, month).purchaseTotal;
      expect(m.kopecks < weeks.kopecks, isTrue);
      final list = _shop.build(p, cityId: kyiv, range: month);
      final onion = list.items.firstWhere((i) => i.ingredientId == 'onion');
      expect(onion.needed, Quantity.of(550, Unit.g));
      expect(onion.packs, 1);
    });

    test('shopping list without range uses the whole plan', () {
      final all = _shop.build(p, cityId: kyiv);
      final ranged = _shop.build(p, cityId: kyiv, range: month);
      expect(all.purchaseTotal, ranged.purchaseTotal);
    });

    test('entries outside the range are ignored', () {
      final list = _shop.build(p, cityId: kyiv, range: week2);
      expect(list.items.any((i) => i.ingredientId == 'egg'), isFalse);
    });
  });
}
