import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../auth/data/auth_providers.dart';
import '../domain/group_repository.dart';
import 'in_memory_group_repository.dart';

/// Group storage. For now the in-memory stub; the app start will replace it
/// with the Firestore one, tests replace it with their own instance.
final Provider<FamilyGroupRepository> familyGroupRepositoryProvider =
    Provider<FamilyGroupRepository>((ref) => InMemoryGroupRepository());

/// The group of the signed-in person, or null (guest or no group).
final StreamProvider<GroupView?> myGroupProvider = StreamProvider<GroupView?>(
  (ref) {
    final user = ref.watch(authUserProvider).value;
    if (user == null) return Stream.value(null);
    return ref.watch(familyGroupRepositoryProvider).watchGroupOf(user.uid);
  },
);
