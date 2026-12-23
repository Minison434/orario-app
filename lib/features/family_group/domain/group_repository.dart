import 'family_group.dart';

/// What one person sees of their group: the group id, the members and, for
/// the owner only, the invitations that are still waiting for an answer.
class GroupView {
  GroupView({
    required this.id,
    required this.group,
    List<Invitation> pendingInvitations = const [],
  }) : pendingInvitations = List.unmodifiable(pendingInvitations);

  final String id;
  final FamilyGroup group;
  final List<Invitation> pendingInvitations;
}

/// The storage is not reachable (no configuration, no network, signed out).
class GroupUnavailableException implements Exception {
  const GroupUnavailableException();
  @override
  String toString() => 'GroupUnavailableException';
}

/// Everything the screens do with family groups. A person is in at most one
/// group. Rule violations throw [GroupRuleException] (or [StateError] for
/// invitations that are not pending), the same as the pure domain does.
abstract class FamilyGroupRepository {
  /// The group of [userId] now and after every change, or null without one.
  Stream<GroupView?> watchGroupOf(String userId);

  /// Creates a group with [userId] as its owner.
  Future<GroupView> createGroup(String userId);

  /// Owner only. Returns the invitation; its id is the secret code to share.
  Future<Invitation> invite(String actorId, GroupRole role);

  /// Owner only.
  Future<void> revokeInvitation(String actorId, String inviteId);

  /// The invited person joins with the role from the invitation.
  Future<void> acceptInvitation(String userId, String inviteId);

  Future<void> declineInvitation(String inviteId);

  /// [actorId] leaves (same id as [targetId]) or the owner removes someone.
  Future<void> removeMember(String actorId, String targetId);

  Future<void> changeRole(String actorId, String targetId, GroupRole role);

  /// A member sets or clears (null or empty) their own name in the group.
  Future<void> setMyName(String userId, String? name);

  /// Owner only. Removes the group for everybody.
  Future<void> deleteGroup(String actorId);

  /// Removes everything stored about [userId] before the account is deleted:
  /// the owner's group is deleted for everybody, any other member just leaves.
  /// Does nothing when the person is in no group.
  Future<void> deleteMyData(String userId);
}
