import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/features/budget/domain/budget_plan.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/nutrition/data/nutrition_providers.dart';
import 'package:my_app/features/planner/data/auto_plan_provider.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/portion/data/portion_providers.dart';
import 'package:my_app/features/portion/domain/portion_profile.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('without a family one person is planned for, by the personal profile', () {
    const nobody = FamilySummary([]);
    expect(nobody.defaultPortionsFor(DishGroup.soup), 1);
    expect(nobody.defaultPortionsFor(null), 1);
    final eater = FamilySummary(const [], profile: const PortionProfile().withPercent(DishGroup.soup, 150));
    expect(eater.defaultPortionsFor(DishGroup.soup), 2);
    expect(eater.defaultPortionsFor(DishGroup.salad), 1);
  });

  testWidgets('auto plan portions follow the dish group', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 12, 21)),
      ],
    );

    await tester.runAsync(() async {
      await container.read(seedDataProvider.future);
      await container.read(mealPlanProvider.future);
      await container.read(familyProvider.future);
      await container.read(portionProfileProvider.future);
      await container.read(foodPreferencesProvider.future);
      await container.read(calorieGoalProvider.future);
      await container.read(budgetProvider.future);
    });

    // One member who is "me", eats 150 percent of soup and the standard rest.
    await tester.runAsync(() async { // the family is saved through a queue that needs real time
      await container
          .read(familyProvider.notifier)
          .add(FamilyMember.of('self', MemberType.adult).copyWith(isSelf: true));
      await container.read(portionProfileProvider.notifier).setPercent(DishGroup.soup, 150);
    });

    final summary = container.read(familySummaryProvider);
    // Precondition: the family really gets different portions per dish group.
    expect({for (final g in DishGroup.values) summary.defaultPortionsFor(g)}.length,
        greaterThan(1));

    container.listen(autoPlanProvider(0), (_, _) {});
    final outcome = container.read(autoPlanProvider(0));
    expect(outcome.problem, isNull);
    final entries = outcome.result!.entries;
    expect(entries, isNotEmpty);

    final data = container.read(seedDataProvider).value!;
    for (final e in entries) {
      final recipe = data.recipesById[e.recipeId]!;
      expect(e.portions, summary.defaultPortionsFor(recipe.portionGroup),
          reason: '${recipe.id} in group ${recipe.portionGroup}');
    }
    container.dispose();
  });

  testWidgets('without a family the auto plan cooks for one person', (tester) async {
    final container = await _loaded(tester);
    // Without a family, recipe cards start with one portion too.
    expect(container.read(defaultPortionsProvider), 1);

    container.listen(autoPlanProvider(0), (_, _) {});
    final entries = container.read(autoPlanProvider(0)).result!.entries;
    expect(entries, isNotEmpty);
    expect({for (final e in entries) e.portions}, {1});
    container.dispose();
  });

  testWidgets('a budget that is still loading is not "no budget"', (tester) async {
    final container = await _loaded(tester, budget: _NeverBudget.new);
    container.listen(autoPlanProvider(0), (_, _) {});
    expect(container.read(autoPlanProvider(0)).problem, AutoPlanProblem.loading);
    container.dispose();
  });
}

class _NeverBudget extends BudgetNotifier {
  @override
  Future<BudgetSetting?> build() => Completer<BudgetSetting?>().future;
}

/// A container with everything the auto plan reads loaded, and no family.
Future<ProviderContainer> _loaded(WidgetTester tester, {BudgetNotifier Function()? budget}) async {
  SharedPreferences.setMockInitialValues({});
  final container = ProviderContainer(
    overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(DateTime.utc(2026, 12, 21)),
      if (budget != null) budgetProvider.overrideWith(budget),
    ],
  );
  await tester.runAsync(() async {
    await container.read(seedDataProvider.future);
    await container.read(mealPlanProvider.future);
    await container.read(familyProvider.future);
    await container.read(portionProfileProvider.future);
    await container.read(foodPreferencesProvider.future);
    await container.read(calorieGoalProvider.future);
    if (budget == null) await container.read(budgetProvider.future);
  });
  return container;
}
