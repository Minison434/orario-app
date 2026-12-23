import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/features/budget/domain/budget_plan.dart';
import 'package:my_app/features/budget/domain/budget_store.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/plan_store.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';
import 'package:my_app/features/shopping/domain/checked_store.dart';

/// A store that is driven by the test, like a shared one that other people
/// change: [push] is "somebody else changed it".
class FakePlanStore implements PlanStore {
  final controller = StreamController<List<PlanEntry>>();
  final saved = <List<PlanEntry>>[];

  void push(List<PlanEntry> entries) => controller.add(entries);

  @override
  Stream<List<PlanEntry>> watch() => controller.stream;

  @override
  Future<void> save(List<PlanEntry> entries) async => saved.add(entries);
}

class FakeBudgetStore implements BudgetStore {
  final controller = StreamController<BudgetSetting?>();
  final calls = <String>[];

  @override
  Stream<BudgetSetting?> watch() => controller.stream;

  @override
  Future<void> save(PlanPeriod period, Money amount) async =>
      calls.add('save ${period.name} ${amount.kopecks}');

  @override
  Future<void> clear() async => calls.add('clear');
}

class FakeCheckedStore implements CheckedStore {
  final controller = StreamController<Set<String>>();
  final calls = <String>[];

  @override
  Stream<Set<String>> watch() => controller.stream;

  @override
  Future<void> setChecked(String key, bool checked) async =>
      calls.add('$key=$checked');
}

PlanEntry entry(String recipe) => PlanEntry(
      date: DateTime.utc(2026, 10, 14),
      meal: MealType.dinner,
      recipeId: recipe,
      portions: 2,
    );

void main() {
  test('the plan comes from the store, follows its changes and saves into it', () async {
    final store = FakePlanStore();
    final c = ProviderContainer(overrides: [planStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);

    final first = c.read(mealPlanProvider.future);
    store.push([entry('borscht')]);
    expect((await first).entries.single.recipeId, 'borscht');

    // Somebody else adds a dish: it shows up without any action here.
    store.push([entry('borscht'), entry('syrnyky')]);
    await Future<void>.delayed(Duration.zero);
    expect(c.read(mealPlanProvider).value!.entries, hasLength(2));

    // A change made here goes to the store.
    final n = c.read(mealPlanProvider.notifier);
    await n.remove(c.read(mealPlanProvider).value!.entries.first);
    expect(store.saved.single.map((e) => e.recipeId), ['syrnyky']);
    expect(c.read(mealPlanProvider).value!.entries, hasLength(1));
  });

  test('a failing store shows as an error, not as an empty plan', () async {
    final store = FakePlanStore();
    final c = ProviderContainer(overrides: [planStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    final first = c.read(mealPlanProvider.future);
    store.controller.addError(StateError('no access'));
    await expectLater(first, throwsStateError);
  });

  test('the budget comes from the store and is saved into it', () async {
    final store = FakeBudgetStore();
    final c = ProviderContainer(overrides: [budgetStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);

    final first = c.read(budgetProvider.future);
    store.controller.add(null);
    expect(await first, isNull);

    store.controller.add(BudgetSetting(period: PlanPeriod.week, amount: Money(500000)));
    await Future<void>.delayed(Duration.zero);
    expect(c.read(budgetProvider).value!.amount.kopecks, 500000);

    await c.read(budgetProvider.notifier).set(PlanPeriod.day, Money(30000));
    await c.read(budgetProvider.notifier).clear();
    expect(store.calls, ['save day 30000', 'clear']);
    expect(c.read(budgetProvider).value, isNull);
  });

  test('a budget that is not positive never reaches the store', () async {
    final store = FakeBudgetStore();
    final c = ProviderContainer(overrides: [budgetStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);
    final first = c.read(budgetProvider.future);
    store.controller.add(null);
    await first;
    await expectLater(
      c.read(budgetProvider.notifier).set(PlanPeriod.day, Money(0)),
      throwsArgumentError,
    );
    expect(store.calls, isEmpty);
  });

  test('the bought marks come from the store and toggles go into it', () async {
    final store = FakeCheckedStore();
    final c = ProviderContainer(overrides: [checkedStoreProvider.overrideWithValue(store)]);
    addTearDown(c.dispose);

    final first = c.read(checkedItemsProvider.future);
    store.controller.add({'a'});
    expect(await first, {'a'});

    store.controller.add({'a', 'b'}); // somebody else bought b
    await Future<void>.delayed(Duration.zero);
    expect(c.read(checkedItemsProvider).value, {'a', 'b'});

    final n = c.read(checkedItemsProvider.notifier);
    await n.toggle('a'); // unmark
    await n.toggle('c'); // mark
    expect(store.calls, ['a=false', 'c=true']);
    expect(c.read(checkedItemsProvider).value, {'b', 'c'});
  });
}
