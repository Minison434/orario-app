/// Roles of people in a family group. There is exactly one owner per group.
enum GroupRole { owner, member, guest, child }

enum GroupAction {
  viewPlan, viewShopping, markPurchased, editPlan, editBudget,
  invite, manageMembers, deleteGroup, leaveGroup,
}

/// Permission matrix. Top-level function.
bool can(GroupRole role, GroupAction action) {
  switch (role) {
    case GroupRole.owner:
      return [
        GroupAction.viewPlan,
        GroupAction.viewShopping,
        GroupAction.markPurchased,
        GroupAction.editPlan,
        GroupAction.editBudget,
        GroupAction.invite,
        GroupAction.manageMembers,
        GroupAction.deleteGroup,
      ].contains(action);
    case GroupRole.member:
      return [
        GroupAction.viewPlan,
        GroupAction.viewShopping,
        GroupAction.markPurchased,
        GroupAction.editPlan,
        GroupAction.editBudget,
        GroupAction.leaveGroup,
      ].contains(action);
    case GroupRole.guest:
      return [
        GroupAction.viewPlan,
        GroupAction.viewShopping,
        GroupAction.leaveGroup,
      ].contains(action);
    case GroupRole.child:
      return [
        GroupAction.viewPlan,
        GroupAction.viewShopping,
        GroupAction.markPurchased,
        GroupAction.leaveGroup,
      ].contains(action);
  }
}

enum InviteStatus { pending, accepted, declined, revoked, expired }

class Invitation {
  final String id;
  final GroupRole role;
  final DateTime createdAt;
  final Duration ttl;
  final InviteStatus _status;

  const Invitation._(
    this.id,
    this.role,
    this.createdAt,
    this.ttl,
    this._status,
  );

  factory Invitation.create({
    required String id,
    required GroupRole role,
    required DateTime createdAt,
    Duration? ttl,
  }) {
    if (id.isEmpty) throw ArgumentError('ID cannot be empty');
    if (role == GroupRole.owner) throw ArgumentError('Owner role cannot be invited');
    final duration = ttl ?? const Duration(days: 7);
    if (duration.isNegative || duration.inMilliseconds == 0) {
      throw ArgumentError('TTL must be positive');
    }
    return Invitation._(id, role, createdAt, duration, InviteStatus.pending);
  }

  /// True once the invitation was accepted (an accepted invitation never expires).
  bool get isAccepted => _status == InviteStatus.accepted;

  /// The status at [now]: a pending invitation turns into expired after its ttl.
  InviteStatus statusAt(DateTime now) {
    if (_status != InviteStatus.pending) {
      return _status;
    }
    final expiry = createdAt.add(ttl);
    if (now.isAtSameMomentAs(expiry) || now.isAfter(expiry)) {
      return InviteStatus.expired;
    }
    return _status;
  }

  Invitation accept(DateTime now) {
    if (statusAt(now) != InviteStatus.pending) {
      throw StateError('Invitation is not pending');
    }
    return Invitation._(id, role, createdAt, ttl, InviteStatus.accepted);
  }

  Invitation decline(DateTime now) {
    if (statusAt(now) != InviteStatus.pending) {
      throw StateError('Invitation is not pending');
    }
    return Invitation._(id, role, createdAt, ttl, InviteStatus.declined);
  }

  Invitation revoke(DateTime now) {
    if (statusAt(now) != InviteStatus.pending) {
      throw StateError('Invitation is not pending');
    }
    return Invitation._(id, role, createdAt, ttl, InviteStatus.revoked);
  }
}

class GroupMember {
  const GroupMember(this.userId, this.role, {this.name});
  final String userId;
  final GroupRole role;

  /// Optional display name the person chose for this group (null = none).
  final String? name;
}

const int maxMemberNameLength = 30;

/// Trims [raw]; returns null for an empty name. Throws [GroupRuleException]
/// when the name is too long or has control characters.
String? normalizeMemberName(String? raw) {
  final name = raw?.trim() ?? '';
  if (name.isEmpty) return null;
  if (name.runes.length > maxMemberNameLength) {
    throw GroupRuleException('Name is too long');
  }
  if (name.runes.any((r) => r < 0x20 || r == 0x7f)) {
    throw GroupRuleException('Name has control characters');
  }
  return name;
}

class GroupRuleException implements Exception {
  GroupRuleException(this.message);
  final String message;
  @override
  String toString() => 'GroupRuleException: $message';
}

class FamilyGroup {
  final List<GroupMember> members;

  FamilyGroup(List<GroupMember> members) : members = List.unmodifiable(members) {
    if (members.isEmpty) {
      throw ArgumentError('Member list cannot be empty');
    }
    int ownerCount = 0;
    final ids = <String>{};
    for (final m in members) {
      if (m.userId.isEmpty) throw ArgumentError('User ID cannot be empty');
      if (m.role == GroupRole.owner) ownerCount++;
      if (!ids.add(m.userId)) throw ArgumentError('User IDs must be unique');
    }
    if (ownerCount != 1) {
      throw ArgumentError('There must be exactly one owner');
    }
  }

  String get ownerId {
    for (var m in members) {
      if (m.role == GroupRole.owner) return m.userId;
    }
    throw StateError('No owner found');
  }

  GroupRole? roleOf(String userId) {
    for (var m in members) {
      if (m.userId == userId) return m.role;
    }
    return null;
  }

  bool canDo(String userId, GroupAction action) {
    final role = roleOf(userId);
    if (role == null) return false;
    return can(role, action);
  }

  FamilyGroup join(String userId, Invitation accepted) {
    if (userId.isEmpty) throw ArgumentError('User ID cannot be empty');
    if (!accepted.isAccepted) throw StateError('Invitation must be accepted');
    if (roleOf(userId) != null) {
      throw StateError('User is already a member');
    }

    final newMembers = List<GroupMember>.from(members);
    newMembers.add(GroupMember(userId, accepted.role));
    return FamilyGroup(newMembers);
  }

  FamilyGroup removeMember(String actorId, String targetId) {
    final actor = _memberOrThrow(actorId, 'Actor');
    final target = _memberOrThrow(targetId, 'Target');
    if (target.role == GroupRole.owner) {
      throw GroupRuleException('Owner cannot be removed');
    }
    // Removing yourself is leaving the group; removing somebody else is managing.
    final action = actorId == targetId ? GroupAction.leaveGroup : GroupAction.manageMembers;
    if (!can(actor.role, action)) {
      throw GroupRuleException('Actor is not allowed to ${action.name}');
    }
    return FamilyGroup(members.where((m) => m.userId != targetId).toList());
  }

  GroupMember _memberOrThrow(String userId, String who) {
    for (final m in members) {
      if (m.userId == userId) return m;
    }
    throw GroupRuleException('$who is not a member');
  }

  FamilyGroup changeRole(String actorId, String targetId, GroupRole newRole) {
    final actor = _memberOrThrow(actorId, 'Actor');
    final target = _memberOrThrow(targetId, 'Target');
    if (!can(actor.role, GroupAction.manageMembers)) {
      throw GroupRuleException('Actor lacks permission to manage members');
    }
    if (target.role == GroupRole.owner) {
      throw GroupRuleException('Target is owner');
    }
    if (newRole == GroupRole.owner) {
      throw GroupRuleException('Cannot change role to owner');
    }

    final newMembers = members.map((m) {
      if (m.userId == targetId) return GroupMember(m.userId, newRole, name: m.name);
      return m;
    }).toList();

    return FamilyGroup(newMembers);
  }

  /// A member sets (or clears, with null or empty) only their own name.
  FamilyGroup setName(String userId, String? name) {
    final clean = normalizeMemberName(name);
    _memberOrThrow(userId, 'Actor');
    return FamilyGroup([
      for (final m in members)
        if (m.userId == userId) GroupMember(m.userId, m.role, name: clean) else m,
    ]);
  }

  factory FamilyGroup.create(String ownerId) {
    if (ownerId.isEmpty) throw ArgumentError('Owner ID cannot be empty');
    return FamilyGroup([GroupMember(ownerId, GroupRole.owner)]);
  }
}
