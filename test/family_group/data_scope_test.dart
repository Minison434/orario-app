import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/features/budget/data/local_budget_store.dart';
import 'package:my_app/features/budget/domain/budget_plan.dart';
import 'package:my_app/features/budget/domain/budget_store.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
import 'package:my_app/features/family_group/data/group_providers.dart';
import 'package:my_app/features/family_group/data/in_memory_group_repository.dart';
import 'package:my_app/features/family_group/domain/family_group.dart';
import 'package:my_app/features/planner/data/local_plan_store.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/plan_store.dart';
import 'package:my_app/features/planner/domain/shareable_recipe.dart';
import 'package:my_app/features/shopping/data/local_checked_store.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';
import 'package:my_app/features/shopping/domain/checked_store.dart';

class _GroupPlan implements PlanStore {
  _GroupPlan(this.groupId);
  final String groupId;
  final saved = <List<PlanEntry>>[];
  @override
  Stream<List<PlanEntry>> watch() => Stream.value(const []);
  @override
  Future<void> save(List<PlanEntry> entries) async => saved.add(entries);
}

class _GroupBudget implements BudgetStore {
  _GroupBudget(this.groupId);
  final String groupId;
  @override
  Stream<BudgetSetting?> watch() => Stream.value(null);
  @override
  Future<void> save(PlanPeriod period, Money amount) async {}
  @override
  Future<void> clear() async {}
}

class _GroupChecked implements CheckedStore {
  _GroupChecked(this.groupId);
  final String groupId;
  @override
  Stream<Set<String>> watch() => Stream.value(const {});
  @override
  Future<void> setChecked(String key, bool checked) async {}
}

class _Factory implements GroupDataFactory {
  @override
  PlanStore plan(String groupId) => _GroupPlan(groupId);
  @override
  BudgetStore budget(String groupId) => _GroupBudget(groupId);
  @override
  CheckedStore checked(String groupId) => _GroupChecked(groupId);
}

ProviderContainer _container(
  InMemoryGroupRepository repo, {
  String? uid = 'me',
  bool factory = true,
}) {
  final c = ProviderContainer(
    overrides: [
      familyGroupRepositoryProvider.overrideWithValue(repo),
      if (factory) groupDataFactoryProvider.overrideWithValue(_Factory()),
      authUserProvider.overrideWith(
        (ref) => Stream.value(uid == null ? null : AuthUser(uid: uid)),
      ),
    ],
  );
  addTearDown(c.dispose);
  return c;
}

/// Waits for the group to be known: a fixed pause is not enough on a busy PC.
Future<void> _settle(ProviderContainer c) async {
  await Future<void>.delayed(const Duration(milliseconds: 20));
  for (var i = 0; i < 300 && c.read(dataScopeProvider) is WaitingScope; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  test(
    'without a group (or without shared storage) the data is personal',
    () async {
      final c = _container(InMemoryGroupRepository());
      c.listen(dataScopeProvider, (_, _) {});
      await _settle(c);
      expect(c.read(dataScopeProvider), isA<PersonalScope>());
      expect(c.read(planStoreProvider), isA<LocalPlanStore>());
      expect(c.read(budgetStoreProvider), isA<LocalBudgetStore>());
      expect(c.read(checkedStoreProvider), isA<LocalCheckedStore>());

      final repo = InMemoryGroupRepository();
      await repo.createGroup('me');
      final off = _container(repo, factory: false);
      off.listen(dataScopeProvider, (_, _) {});
      await _settle(off);
      expect(off.read(dataScopeProvider), isA<PersonalScope>());
    },
  );

  test('while the group is not known yet nothing is shown or saved', () async {
    final c = _container(InMemoryGroupRepository());
    expect(c.read(dataScopeProvider), isA<WaitingScope>());
    expect(c.read(planStoreProvider), isA<BlockedPlanStore>());
    await expectLater(c.read(planStoreProvider).save([]), throwsStateError);
  });

  test(
    'a person in a group works on the shared data, and goes back after leaving',
    () async {
      final repo = InMemoryGroupRepository();
      final view = await repo.createGroup('me');
      final c = _container(repo);
      c.listen(dataScopeProvider, (_, _) {});
      c.listen(myGroupProvider, (_, _) {});
      await _settle(c);
      expect(c.read(dataScopeProvider), GroupScope(view.id));
      expect((c.read(planStoreProvider) as _GroupPlan).groupId, view.id);
      expect((c.read(budgetStoreProvider) as _GroupBudget).groupId, view.id);
      expect((c.read(checkedStoreProvider) as _GroupChecked).groupId, view.id);

      await repo.deleteGroup('me');
      await _settle(c);
      expect(c.read(dataScopeProvider), isA<PersonalScope>());
      expect(c.read(planStoreProvider), isA<LocalPlanStore>());
    },
  );

  test(
    'an own recipe does not go into the shared plan, but into the personal one',
    () async {
      final repo = InMemoryGroupRepository();
      await repo.createGroup('me');
      final c = _container(repo);
      c.listen(mealPlanProvider, (_, _) {});
      c.listen(myGroupProvider, (_, _) {});
      await _settle(c);
      await c.read(mealPlanProvider.future);
      final n = c.read(mealPlanProvider.notifier);
      expect(
        () => n.add(
          date: DateTime.utc(2026, 10, 14),
          meal: MealType.lunch,
          recipeId: 'own_17',
        ),
        throwsA(isA<OwnRecipeNotSharedException>()),
      );
      await n.add(
        date: DateTime.utc(2026, 10, 14),
        meal: MealType.lunch,
        recipeId: 'borscht',
      );
      expect(
        c.read(mealPlanProvider).value!.entries.single.recipeId,
        'borscht',
      );
    },
  );

  test('which recipes are shareable', () {
    expect(isShareableRecipeId('borscht'), isTrue);
    expect(isShareableRecipeId('own_1700'), isFalse);
  });

  test('a shared entry round-trips through its document and bad documents are dropped', () {
    final e = PlanEntry(
      date: DateTime.utc(2026, 10, 14),
      meal: MealType.snack,
      recipeId: 'syrnyky',
      portions: 3,
      batchId: 'syrnyky@2026-10-14-snack',
    );
    final back = planEntryFromMap(e.id, planEntryToMap(e))!;
    expect(planEntryToMap(back), planEntryToMap(e));
    expect(back.id, e.id);

    final good = planEntryToMap(e);
    expect(planEntryFromMap('bad id', good), isNull);
    expect(planEntryFromMap(e.id, {...good, 'portions': 0}), isNull);
    expect(planEntryFromMap(e.id, {...good, 'portions': 2.5}), isNull);
    expect(planEntryFromMap(e.id, {...good, 'meal': 'brunch'}), isNull);
    expect(planEntryFromMap(e.id, {...good, 'date': '2026-1-5'}), isNull);
    expect(planEntryFromMap(e.id, {...good, 'recipe': 5}), isNull);
    expect(planEntryFromMap(e.id, {...good, 'batch': 5}), isNull);
    expect(planEntryFromMap(e.id, {'date': good['date']}), isNull);
  });

  test('what each role may change', () async {
    final expected = {
      GroupRole.owner: [true, true, true],
      GroupRole.member: [true, true, true],
      GroupRole.child: [false, false, true],
      GroupRole.guest: [false, false, false],
    };
    for (final entry in expected.entries) {
      final repo = InMemoryGroupRepository();
      await repo.createGroup('boss');
      var uid = 'boss';
      if (entry.key != GroupRole.owner) {
        final inv = await repo.invite('boss', entry.key);
        await repo.acceptInvitation('me', inv.id);
        uid = 'me';
      }
      final c = _container(repo, uid: uid);
      c.listen(canEditPlanProvider, (_, _) {});
      c.listen(canEditBudgetProvider, (_, _) {});
      c.listen(canMarkPurchasedProvider, (_, _) {});
      await _settle(c);
      expect(
        [c.read(canEditPlanProvider), c.read(canEditBudgetProvider), c.read(canMarkPurchasedProvider)],
        entry.value,
        reason: entry.key.name,
      );
    }
  });

  test('the personal plan can always be changed, a waiting one never', () async {
    final personal = _container(InMemoryGroupRepository(), factory: false);
    expect(personal.read(canEditPlanProvider), isTrue);
    expect(personal.read(canMarkPurchasedProvider), isTrue);
    final waiting = _container(InMemoryGroupRepository());
    expect(waiting.read(canEditPlanProvider), isFalse);
  });
}
