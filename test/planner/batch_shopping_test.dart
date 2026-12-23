import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/batch_plan.dart';
import 'package:my_app/features/planner/domain/copy_week.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/period_summary.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/domain/storage.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';

import '../domain/fixtures.dart';

/// 2 servings: 500 g beet, so a portion is 250 g. Kept 3 days in the fridge.
final _stew = Recipe(
  id: 'stew',
  title: 'Рагу',
  servings: 2,
  minutes: 30,
  ingredients: [
    RecipeIngredient(ingredientId: 'beet', quantity: Quantity.of(500, Unit.g)),
  ],
  steps: const ['Варити.'],
  storage: const Storage(fridgeDays: 3),
);

final _recipes = {_stew.id: _stew};

/// Beet: a 500 g pack costs 10 UAH.
final _book = PriceBook([price('beet', Money.uah(10), Quantity.of(500, Unit.g))]);

final _batchId = newBatchId(_stew.id, DateTime.utc(2026, 10, 12), MealType.dinner);

PlanEntry _e(DateTime date, int portions, {String? batch}) => PlanEntry(
      date: date,
      meal: MealType.dinner,
      recipeId: _stew.id,
      portions: portions,
      batchId: batch,
    );

DateTime _d(int month, int day) => DateTime.utc(2026, month, day);

ShoppingListBuilder get _builder => ShoppingListBuilder(
      priceBook: _book,
      ingredients: ingredients,
      recipes: _recipes,
    );

Money _bought(MealPlan p, DateRange r) => _builder.build(p, cityId: kyiv, range: r).purchaseTotal;

PeriodSummary _summary(MealPlan p, DateRange r) => summarizePeriod(
      plan: p,
      range: r,
      recipes: _recipes,
      calculator: CostCalculator(priceBook: _book, ingredients: ingredients),
      shoppingBuilder: _builder,
      cityId: kyiv,
    );

/// The same entries without any batch: what a plan of single days buys.
MealPlan _plain(MealPlan p) => MealPlan([for (final e in p.entries) _e(e.date, e.portions)]);

void main() {
  group('batch of one day', () {
    test('is the same as a dish for one day', () {
      final batch = MealPlan([_e(_d(10, 12), 2, batch: _batchId)]);
      final plain = MealPlan([_e(_d(10, 12), 2)]);
      final week = DateRange.week(_d(10, 12));
      expect(_bought(batch, week), _bought(plain, week));
      expect(_bought(batch, week).kopecks, greaterThan(0));
      expect(cookingOf(batch, batch.entries.single)!.days, 1);
    });
  });

  group('batch of several days', () {
    final threeDays = MealPlan([
      _e(_d(10, 12), 2, batch: _batchId),
      _e(_d(10, 13), 2, batch: _batchId),
      _e(_d(10, 14), 2, batch: _batchId),
    ]);

    test('the cooking day buys the whole batch, the next days buy nothing', () {
      final week = DateRange.week(_d(10, 12));
      final whole = _builder.build(_plain(threeDays), cityId: kyiv).purchaseTotal;
      expect(_bought(threeDays, week), whole);
      expect(entriesBoughtIn(threeDays, DateRange.day(_d(10, 12))), hasLength(3));
      expect(entriesBoughtIn(threeDays, DateRange.day(_d(10, 13))), isEmpty);
      expect(entriesBoughtIn(threeDays, DateRange.day(_d(10, 14))), isEmpty);
      expect(_bought(threeDays, DateRange.day(_d(10, 13))), Money.zero);
    });

    test('cooking info: cook day, days and portions of the batch', () {
      final info = cookingOf(threeDays, threeDays.entries[1])!;
      expect(info.isCookDay, isFalse);
      expect(info.cookDate, _d(10, 12));
      expect(info.days, 3);
      expect(info.totalPortions, 6);
      expect(cookingOf(threeDays, threeDays.entries[0])!.isCookDay, isTrue);
    });

    test('a batch across the week border: the new week buys nothing', () {
      final plan = MealPlan([
        _e(_d(10, 31), 2, batch: _batchId),
        _e(_d(11, 1), 2, batch: _batchId),
        _e(_d(11, 2), 2, batch: _batchId),
      ]);
      final whole = _builder.build(_plain(plan), cityId: kyiv).purchaseTotal;
      // Oct 26 - Nov 1: the cooking day is in it, so the whole batch is bought.
      expect(_bought(plan, DateRange.week(_d(10, 31))), whole);
      expect(_bought(plan, DateRange.week(_d(11, 2))), Money.zero);
    });

    test('a batch across the month border: November buys nothing', () {
      final plan = MealPlan([
        _e(_d(10, 31), 2, batch: _batchId),
        _e(_d(11, 1), 2, batch: _batchId),
        _e(_d(11, 2), 2, batch: _batchId),
      ]);
      final whole = _builder.build(_plain(plan), cityId: kyiv).purchaseTotal;
      expect(_bought(plan, DateRange.month(_d(10, 1))), whole);
      expect(_bought(plan, DateRange.month(_d(11, 1))), Money.zero);
    });

    test('the cooking day deleted: the next day buys the rest', () {
      final plan = MealPlan([
        _e(_d(10, 13), 2, batch: _batchId),
        _e(_d(10, 14), 2, batch: _batchId),
      ]);
      final week = DateRange.week(_d(10, 12));
      final whole = _builder.build(_plain(plan), cityId: kyiv).purchaseTotal;
      expect(_bought(plan, week), whole);
      expect(entriesBoughtIn(plan, DateRange.day(_d(10, 13))), hasLength(2));
      expect(entriesBoughtIn(plan, DateRange.day(_d(10, 14))), isEmpty);
      final info = cookingOf(plan, plan.entries[0])!;
      expect(info.isCookDay, isTrue);
      expect(info.days, 2);
    });

    test('copy of a week with a batch buys on the cooking day of the copy', () {
      final change = copyWeek(threeDays, _d(10, 12), _d(10, 19), WeekCopyMode.replace);
      final copied = MealPlan([...threeDays.entries, ...change.added]);
      final source = DateRange.week(_d(10, 12));
      final target = DateRange.week(_d(10, 19));
      expect(_bought(copied, target), _bought(copied, source));
      expect(entriesBoughtIn(copied, DateRange.day(_d(10, 19))), hasLength(3));
      expect(entriesBoughtIn(copied, DateRange.day(_d(10, 20))), isEmpty);
    });

    test('a copy that keeps one dish of a batch makes it a plain dish', () {
      final busy = MealPlan([
        _e(_d(10, 19), 2),
        _e(_d(10, 20), 2),
        ...threeDays.entries,
      ]);
      final change = copyWeek(busy, _d(10, 12), _d(10, 19), WeekCopyMode.fillEmpty);
      expect(change.added, hasLength(1));
      expect(change.added.single.date, _d(10, 21));
      expect(change.added.single.batchId, isNull);
      final copied = MealPlan([...busy.entries, ...change.added]);
      expect(
        _bought(copied, DateRange.day(_d(10, 21))),
        _bought(MealPlan([_e(_d(10, 21), 2)]), DateRange.day(_d(10, 21))),
      );
    });

    test('a family: unequal portions buy for all 7 portions on the cooking day', () {
      final family = MealPlan([
        _e(_d(10, 12), 3, batch: _batchId),
        _e(_d(10, 13), 2, batch: _batchId),
        _e(_d(10, 14), 2, batch: _batchId),
      ]);
      final week = DateRange.week(_d(10, 12));
      final seven = MealPlan([_e(_d(10, 12), 7)]);
      expect(_bought(family, week), _bought(seven, week));
      final item = _builder.build(family, cityId: kyiv, range: week).items.single;
      expect(item.needed.milli, Quantity.of(1750, Unit.g).milli);
    });

    test('leftovers count what was bought, not only what was eaten', () {
      // Cooking day only: 2 of 6 portions eaten, the whole batch bought.
      final summary = _summary(threeDays, DateRange.day(_d(10, 12)));
      expect(summary.dishCostTotal, const Money.uah(10));
      expect(summary.purchaseTotal, const Money.uah(30));
      expect(summary.leftoverValue, Money.zero);
    });
  });
}
