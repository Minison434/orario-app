import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/domain/copy_week.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/week_template.dart';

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

WeekDish dish(
  int weekday,
  MealType meal,
  String recipe, {
  int portions = 2,
  String? group,
}) =>
    WeekDish(
      weekday: weekday,
      meal: meal,
      recipeId: recipe,
      portions: portions,
      group: group,
    );

void main() {
  group('template name', () {
    test('a name has 1 to 40 characters after cleaning', () {
      expect(cleanTemplateName(''), isNull);
      expect(cleanTemplateName('   \n\t '), isNull);
      expect(cleanTemplateName('a'), 'a');
      expect(cleanTemplateName('a' * 40), 'a' * 40);
      expect(cleanTemplateName('a' * 41), isNull);
    });

    test('whitespace around and inside is collapsed before the length check', () {
      expect(cleanTemplateName('  Work \n\n   week  '), 'Work week');
      expect(cleanTemplateName('${'a' * 40}   '), 'a' * 40);
    });

    test('the length counts characters, not bytes', () {
      expect(cleanTemplateName('я' * 40), 'я' * 40);
      expect(cleanTemplateName('я' * 41), isNull);
    });
  });

  group('templateFromWeek', () {
    final plan = MealPlan([
      e(oct(5), MealType.lunch, 'stew', batch: 'B1', id: 'a1'),
      e(oct(7), MealType.lunch, 'stew', batch: 'B1', id: 'a2'),
      e(oct(9), MealType.dinner, 'pie', batch: 'B2', id: 'a3'), // one dish of B2
      e(oct(10), MealType.breakfast, 'oat', id: 'a4'),
      e(oct(12), MealType.lunch, 'next', batch: 'B3', id: 'a5'), // next week
    ]);

    test('keeps the week, cleans the name, renumbers batches, drops lone batches', () {
      final t = templateFromWeek(plan, oct(7), id: 'tpl1', name: '  Week   A ');
      expect(t, isNotNull);
      expect(t!.id, 'tpl1');
      expect(t.name, 'Week A');
      expect(t.dishes, [
        dish(1, MealType.lunch, 'stew', group: '1'),
        dish(3, MealType.lunch, 'stew', group: '1'),
        dish(5, MealType.dinner, 'pie'),
        dish(6, MealType.breakfast, 'oat'),
      ]);
    });

    test('an empty week gives null', () {
      expect(templateFromWeek(plan, oct(19), id: 'x', name: 'Empty'), isNull);
    });

    test('an invalid name gives null', () {
      expect(templateFromWeek(plan, oct(7), id: 'x', name: ''), isNull);
      expect(templateFromWeek(plan, oct(7), id: 'x', name: 'a' * 41), isNull);
    });
  });

  group('applyTemplate', () {
    final template = WeekTemplate(
      id: 't',
      name: 'Tpl',
      dishes: [
        dish(1, MealType.breakfast, 'oat', portions: 2),
        dish(2, MealType.lunch, 'borscht', portions: 4),
      ],
    );
    final plan = MealPlan([
      e(oct(12), MealType.breakfast, 'egg', id: 'p1'),
      e(oct(14), MealType.dinner, 'fish', id: 'p2'),
    ]);

    test('fill empty adds only into free slots', () {
      final r = applyTemplate(
        plan,
        template,
        oct(12),
        WeekCopyMode.fillEmpty,
        hasRecipe: (_) => true,
      );
      expect(r.change.removed, isEmpty);
      expect(r.change.added.map((x) => x.recipeId), ['borscht']);
      expect(r.missingRecipes, 0);
    });

    test('replace removes the week and puts the template', () {
      final r = applyTemplate(
        plan,
        template,
        oct(12),
        WeekCopyMode.replace,
        hasRecipe: (_) => true,
      );
      expect(r.change.removed.map((x) => x.id).toSet(), {'p1', 'p2'});
      expect(r.change.added.map((x) => x.recipeId), ['oat', 'borscht']);
    });

    test('missing recipes are skipped and counted once each', () {
      final t2 = WeekTemplate(
        id: 't2',
        name: 'T',
        dishes: [
          dish(1, MealType.breakfast, 'ghost'),
          dish(2, MealType.lunch, 'oat'),
          dish(3, MealType.lunch, 'ghost'),
          dish(4, MealType.dinner, 'phantom'),
        ],
      );
      final r = applyTemplate(
        MealPlan([]),
        t2,
        oct(12),
        WeekCopyMode.fillEmpty,
        hasRecipe: (id) => id == 'oat',
      );
      expect(r.missingRecipes, 2);
      expect(r.missingRecipeIds, {'ghost', 'phantom'});
      expect(r.change.added.map((x) => x.recipeId), ['oat']);
    });

    test('when every recipe is missing nothing changes, even in replace mode', () {
      final r = applyTemplate(
        plan,
        template,
        oct(12),
        WeekCopyMode.replace,
        hasRecipe: (_) => false,
      );
      expect(r.change.isEmpty, isTrue);
      expect(r.missingRecipes, 2);
    });

    test('a batch of the template stays one cooking', () {
      final batchTemplate = WeekTemplate(
        id: 'b',
        name: 'B',
        dishes: [
          dish(1, MealType.lunch, 'stew', group: '1'),
          dish(3, MealType.lunch, 'stew', group: '1'),
        ],
      );
      final r = applyTemplate(
        MealPlan([]),
        batchTemplate,
        oct(19),
        WeekCopyMode.fillEmpty,
        hasRecipe: (_) => true,
      );
      final ids = r.change.added.map((x) => x.batchId).toList();
      expect(ids, ['stew@2026-10-19-lunch', 'stew@2026-10-19-lunch']);
    });
  });
}
