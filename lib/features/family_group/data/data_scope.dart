import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../../budget/domain/budget_plan.dart';
import '../../budget/domain/budget_store.dart';
import '../../../core/money/money.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/domain/plan_store.dart';
import '../../shopping/domain/checked_store.dart';
import '../domain/family_group.dart';
import 'group_providers.dart';

/// Builds the stores of the shared data of one group (plan, budget, bought marks).
abstract class GroupDataFactory {
  PlanStore plan(String groupId);
  BudgetStore budget(String groupId);
  CheckedStore checked(String groupId);
}

/// Null while groups run on the in-memory stub: everything stays on the device.
final Provider<GroupDataFactory?> groupDataFactoryProvider =
    Provider<GroupDataFactory?>((ref) => null);

/// Whose data the plan, the budget and the marks are right now.
sealed class DataScope {
  const DataScope();
}

/// The data of this device (a guest, no group, or groups switched off).
class PersonalScope extends DataScope {
  const PersonalScope();
}

/// The shared data of the group [groupId].
class GroupScope extends DataScope {
  const GroupScope(this.groupId);

  final String groupId;

  @override
  bool operator ==(Object other) =>
      other is GroupScope && other.groupId == groupId;

  @override
  int get hashCode => groupId.hashCode;
}

/// We do not know yet whether the person is in a group. Showing the personal
/// data for a moment and then the group's would let a change land in the wrong place.
class WaitingScope extends DataScope {
  const WaitingScope();
}

/// The group could not be read (for example no network and nothing cached).
class FailedScope extends DataScope {
  const FailedScope(this.error);

  final Object error;

  @override
  bool operator ==(Object other) =>
      other is FailedScope && other.error == error;

  @override
  int get hashCode => error.hashCode;
}

final Provider<DataScope> dataScopeProvider = Provider<DataScope>((ref) {
  if (ref.watch(groupDataFactoryProvider) == null) return const PersonalScope();
  final auth = ref.watch(authUserProvider);
  // Not signed in yet is not "a guest": the sign-in may still be restored.
  if (auth.isLoading && !auth.hasValue) return const WaitingScope();
  if (auth.value == null) return const PersonalScope();
  final group = ref.watch(myGroupProvider);
  return group.when(
    data: (view) => view == null ? const PersonalScope() : GroupScope(view.id),
    loading: () => const WaitingScope(),
    error: (e, _) => FailedScope(e),
  );
});

/// True when the plan is the shared one (own recipes are not shared yet).
final Provider<bool> sharedPlanProvider = Provider<bool>(
  (ref) => ref.watch(dataScopeProvider) is GroupScope,
);

bool _allowed(Ref ref, GroupAction action) {
  return switch (ref.watch(dataScopeProvider)) {
    PersonalScope() => true,
    GroupScope() => () {
        final uid = ref.watch(authUserProvider).value?.uid;
        final view = ref.watch(myGroupProvider).value;
        return uid != null && view != null && view.group.canDo(uid, action);
      }(),
    // Not known yet or not readable: nothing may be changed.
    _ => false,
  };
}

/// May this person change the plan? (always yes for the personal plan)
final Provider<bool> canEditPlanProvider =
    Provider<bool>((ref) => _allowed(ref, GroupAction.editPlan));

/// May this person change the budget?
final Provider<bool> canEditBudgetProvider =
    Provider<bool>((ref) => _allowed(ref, GroupAction.editBudget));

/// May this person mark list lines as bought?
final Provider<bool> canMarkPurchasedProvider =
    Provider<bool>((ref) => _allowed(ref, GroupAction.markPurchased));

// Stores for the moments when no data may be shown or changed: they never
// give data (waiting) or give the error (failed), and refuse every change.

class BlockedPlanStore implements PlanStore {
  const BlockedPlanStore([this.error]);

  final Object? error;

  @override
  Stream<List<PlanEntry>> watch() =>
      error == null ? const Stream.empty() : Stream.error(error!);

  @override
  Future<void> save(List<PlanEntry> entries) =>
      Future.error(StateError('The plan is not available now'));
}

class BlockedBudgetStore implements BudgetStore {
  const BlockedBudgetStore([this.error]);

  final Object? error;

  @override
  Stream<BudgetSetting?> watch() =>
      error == null ? const Stream.empty() : Stream.error(error!);

  @override
  Future<void> save(PlanPeriod period, Money amount) =>
      Future.error(StateError('The budget is not available now'));

  @override
  Future<void> clear() =>
      Future.error(StateError('The budget is not available now'));
}

class BlockedCheckedStore implements CheckedStore {
  const BlockedCheckedStore([this.error]);

  final Object? error;

  @override
  Stream<Set<String>> watch() =>
      error == null ? const Stream.empty() : Stream.error(error!);

  @override
  Future<void> setChecked(String key, bool checked) =>
      Future.error(StateError('The marks are not available now'));
}
