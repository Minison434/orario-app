import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/domain/batch_plan.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/presentation/batch_sheet.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/domain/storage.dart';
import 'package:my_app/core/units/quantity.dart';

Recipe dish({int servings = 6, int fridge = 3, int? freezer = 90}) => Recipe(
      id: 'lasagna',
      title: 'Лазанья',
      servings: servings,
      minutes: 90,
      ingredients: [
        RecipeIngredient(
          ingredientId: 'pasta',
          quantity: Quantity.of(250, Unit.g),
          displayUnit: Unit.g,
        ),
      ],
      steps: const ['s'],
      storage: Storage(fridgeDays: fridge, freezerDays: freezer),
    );

void main() {
  group('distributing a batch', () {
    test('portions are split evenly, the extra ones go to the earlier days', () {
      final plan = distributeBatch(start: DateTime(2026, 10, 19), days: 3, portions: 6);
      expect(plan.map((d) => d.portions), [2, 2, 2]);
      expect(plan.map((d) => d.date.day), [19, 20, 21]);

      final odd = distributeBatch(start: DateTime(2026, 10, 19), days: 3, portions: 7);
      expect(odd.map((d) => d.portions), [3, 2, 2]);
      expect(odd.fold<int>(0, (s, d) => s + d.portions), 7);
    });

    test('days never exceed portions, every day gets at least one', () {
      final plan = distributeBatch(start: DateTime(2026, 10, 19), days: 5, portions: 2);
      expect(plan.length, 2);
      expect(plan.every((d) => d.portions >= 1), isTrue);
    });

    test('the days run across the end of a month', () {
      final plan = distributeBatch(start: DateTime(2026, 10, 30), days: 3, portions: 3);
      expect(plan.map((d) => '${d.date.month}-${d.date.day}'), ['10-30', '10-31', '11-1']);
    });

    test('at most the fridge time of the dish', () {
      expect(maxBatchDays(dish(fridge: 3)), 3);
      expect(maxBatchDays(dish(fridge: 5)), 5);
    });
  });

  group('what a planned portion says about its batch', () {
    final recipe = dish();
    final id = newBatchId(recipe.id, DateTime(2026, 10, 19), MealType.dinner);
    PlanEntry on(int day, {int portions = 2, String? batch}) => PlanEntry(
          date: DateTime(2026, 10, day),
          meal: MealType.dinner,
          recipeId: recipe.id,
          portions: portions,
          batchId: batch ?? id,
        );
    final entries = [on(19), on(20), on(21)];
    final plan = MealPlan(entries);

    test('the first day is the cooking day, with all portions', () {
      final info = batchInfoOf(plan, entries[0], recipe)!;
      expect(info.isCookDay, isTrue);
      expect(info.totalPortions, 6);
      expect(info.cookDate, DateTime.utc(2026, 10, 19));
      expect(info.lastGoodDate, DateTime.utc(2026, 10, 21));
      expect(info.daysLeft, 2);
    });

    test('later days count the days that are left, the last one has none', () {
      expect(batchInfoOf(plan, entries[1], recipe)!.daysLeft, 1);
      final last = batchInfoOf(plan, entries[2], recipe)!;
      expect(last.daysLeft, 0);
      expect(last.expired, isFalse);
      expect(last.isCookDay, isFalse);
    });

    test('a portion planned after the storage time is marked as expired', () {
      final late = on(23);
      final p = MealPlan([...entries, late]);
      expect(batchInfoOf(p, late, recipe)!.expired, isTrue);
    });

    test('no batch id or no storage time: nothing to say', () {
      final single = PlanEntry(
          date: DateTime(2026, 10, 19), meal: MealType.dinner, recipeId: recipe.id, portions: 2);
      expect(batchInfoOf(MealPlan([single]), single, recipe), isNull);
    });
  });

  group('saving', () {
    test('the batch id survives saving and loading', () {
      final e = PlanEntry(
        date: DateTime(2026, 10, 20),
        meal: MealType.lunch,
        recipeId: 'x',
        portions: 2,
        batchId: 'x@2026-10-19-lunch',
      );
      final back = decodePlan(encodePlan([e])).single;
      expect(back.batchId, 'x@2026-10-19-lunch');
    });

    test('a plan saved before batches existed still loads', () {
      const old = '[{"date":"2026-10-19","meal":"dinner","recipe":"borscht","portions":2}]';
      final loaded = decodePlan(old).single;
      expect(loaded.recipeId, 'borscht');
      expect(loaded.batchId, isNull);
    });

    test('copying the settings of an entry keeps its batch', () {
      final e = PlanEntry(
          date: DateTime(2026, 10, 19), meal: MealType.dinner, recipeId: 'x', portions: 2, batchId: 'b');
      expect(e.copyWith(portions: 3).batchId, 'b');
    });
  });

  group('the batch sheet', () {
    Future<BatchChoice?> open(WidgetTester tester, Recipe recipe, Future<void> Function() act) async {
      BatchChoice? result;
      var done = false;
      await tester.pumpWidget(MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: Center(
              child: ElevatedButton(
                onPressed: () async {
                  result = await showBatchSheet(context, recipe: recipe, start: DateTime(2026, 10, 19));
                  done = true;
                },
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      await act();
      await tester.pumpAndSettle();
      expect(done, isTrue);
      return result;
    }

    testWidgets('starts with all portions of the recipe over the fridge days', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      expect(find.text('open'), findsNothing);
      final choice = await open(tester, dish(), () async {
        expect(find.textContaining('Приготувати раз'), findsOneWidget);
        // three days with two portions each
        expect(find.text('2 порції'), findsNWidgets(3));
        await tester.tap(find.text('Додати в план'));
      });
      expect(choice!.portions, 6);
      expect(choice.days, 3);
    });

    testWidgets('fewer days and more portions change the preview', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final choice = await open(tester, dish(), () async {
        await tester.tap(find.byTooltip('Зменшити').last); // days: 3 -> 2
        await tester.pumpAndSettle();
        expect(find.text('3 порції'), findsNWidgets(2));
        await tester.tap(find.text('Додати в план'));
      });
      expect(choice!.days, 2);
      expect(choice.portions, 6);
    });
  });
}
