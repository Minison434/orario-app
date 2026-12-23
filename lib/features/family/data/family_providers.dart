import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../../nutrition/data/nutrition_providers.dart';
import '../../portion/data/portion_providers.dart';
import '../../portion/domain/portion_profile.dart';
import '../domain/family.dart';

const _familyKey = 'family_v1';

/// The family members, saved on the device.
class FamilyNotifier extends AsyncNotifier<List<FamilyMember>> {
  Future<void> _queue = Future.value();

  /// Runs one mutation after the previous one and after the initial load.
  Future<T> _locked<T>(Future<T> Function() op) {
    final r = _queue.then((_) async {
      await future;
      return op();
    });
    _queue = r.then((_) {}, onError: (_) {});
    return r;
  }

  @override
  Future<List<FamilyMember>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return decodeFamily(await readSafe(prefs, _familyKey, isFamilyIntact));
  }

  List<FamilyMember> get _members => [...?state.value];

  Future<void> _save(List<FamilyMember> members) async {
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(
      prefs,
      _familyKey,
      members.isEmpty ? null : encodeFamily(members),
      intact: isFamilyIntact,
    );
    state = AsyncData(members);
  }

  /// An id that is not used yet.
  String newId() => 'm${DateTime.now().microsecondsSinceEpoch}';

  /// Only one member can be "me": marking one clears the mark of the others.
  List<FamilyMember> _singleSelf(List<FamilyMember> list, FamilyMember changed) =>
      changed.isSelf ? [for (final m in list) m.id == changed.id ? m : m.copyWith(isSelf: false)] : list;

  Future<void> add(FamilyMember member) =>
      _locked(() => _save(_singleSelf([..._members, member], member)));

  Future<void> change(FamilyMember member) => _locked(() =>
      _save(_singleSelf([for (final m in _members) m.id == member.id ? member : m], member)));

  Future<void> remove(String id) => _locked(() => _save(_members.where((m) => m.id != id).toList()));
}

final familyProvider =
    AsyncNotifierProvider<FamilyNotifier, List<FamilyMember>>(FamilyNotifier.new);

/// Numbers of the family; an empty family while loading.
final familySummaryProvider = Provider<FamilySummary>((ref) => FamilySummary(
      ref.watch(familyProvider).value ?? const [],
      profile: ref.watch(portionProfileProvider).value ?? const PortionProfile(),
    ));

/// Portions to plan for a new dish: by the family, 2 without one.
final defaultPortionsProvider =
    Provider<int>((ref) => ref.watch(familySummaryProvider).defaultPortions);

/// The daily calorie goal in use: everybody's goals together when there is a
/// family, otherwise the single goal of the person.
final effectiveCalorieGoalProvider = Provider<int>((ref) {
  final family = ref.watch(familySummaryProvider);
  if (!family.isEmpty) return family.totalKcalGoal;
  return ref.watch(calorieGoalProvider).value ?? defaultCalorieGoal;
});
