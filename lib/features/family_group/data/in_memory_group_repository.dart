import 'dart:async';
import 'dart:math';

import '../domain/family_group.dart';
import '../domain/group_repository.dart';

class _Entry {
  _Entry(this.group);
  FamilyGroup group;
  final Map<String, Invitation> invites = {};
}

/// Stub storage that lives only in memory (lost on app restart, one device).
/// It applies the same rules as the domain, so screens and tests behave like
/// the real thing will. To be replaced by the Firestore one.
class InMemoryGroupRepository implements FamilyGroupRepository {
  InMemoryGroupRepository({DateTime Function()? now, String Function()? newId})
      : _now = now ?? DateTime.now,
        _newId = newId ?? _randomCode;

  final DateTime Function() _now;
  final String Function() _newId;
  final Map<String, _Entry> _groups = {};
  final StreamController<void> _changes = StreamController<void>.broadcast();

  static final Random _random = Random.secure();
  static String _randomCode() {
    const chars = 'abcdefghijkmnpqrstuvwxyz23456789';
    return List.generate(24, (_) => chars[_random.nextInt(chars.length)])
        .join();
  }

  String? _groupIdOf(String userId) {
    for (final e in _groups.entries) {
      if (e.value.group.roleOf(userId) != null) return e.key;
    }
    return null;
  }

  GroupView? _viewOf(String userId) {
    final id = _groupIdOf(userId);
    if (id == null) return null;
    final entry = _groups[id]!;
    final now = _now();
    final isOwner = entry.group.canDo(userId, GroupAction.invite);
    return GroupView(
      id: id,
      group: entry.group,
      pendingInvitations: isOwner
          ? entry.invites.values
              .where((i) => i.statusAt(now) == InviteStatus.pending)
              .toList()
          : const [],
    );
  }

  _Entry _entryOf(String userId) {
    final id = _groupIdOf(userId);
    if (id == null) throw GroupRuleException('User is not in a group');
    return _groups[id]!;
  }

  void _notify() => _changes.add(null);

  @override
  Stream<GroupView?> watchGroupOf(String userId) {
    // A controller (not async*) so that cancel returns at once.
    late final StreamController<GroupView?> controller;
    StreamSubscription<void>? sub;
    controller = StreamController<GroupView?>(
      onListen: () {
        controller.add(_viewOf(userId));
        sub = _changes.stream.listen((_) => controller.add(_viewOf(userId)));
      },
      onCancel: () => sub?.cancel(),
    );
    return controller.stream;
  }

  @override
  Future<GroupView> createGroup(String userId) async {
    if (_groupIdOf(userId) != null) {
      throw GroupRuleException('User is already in a group');
    }
    _groups[_newId()] = _Entry(FamilyGroup.create(userId));
    _notify();
    return _viewOf(userId)!;
  }

  @override
  Future<Invitation> invite(String actorId, GroupRole role) async {
    final entry = _entryOf(actorId);
    if (!entry.group.canDo(actorId, GroupAction.invite)) {
      throw GroupRuleException('Actor is not allowed to invite');
    }
    final invitation =
        Invitation.create(id: _newId(), role: role, createdAt: _now());
    entry.invites[invitation.id] = invitation;
    _notify();
    return invitation;
  }

  @override
  Future<void> revokeInvitation(String actorId, String inviteId) async {
    final entry = _entryOf(actorId);
    if (!entry.group.canDo(actorId, GroupAction.invite)) {
      throw GroupRuleException('Actor is not allowed to revoke');
    }
    final invitation = entry.invites[inviteId];
    if (invitation == null) throw GroupRuleException('Invitation not found');
    entry.invites[inviteId] = invitation.revoke(_now());
    _notify();
  }

  MapEntry<String, _Entry> _findInvite(String inviteId) {
    for (final e in _groups.entries) {
      if (e.value.invites.containsKey(inviteId)) return e;
    }
    throw GroupRuleException('Invitation not found');
  }

  @override
  Future<void> acceptInvitation(String userId, String inviteId) async {
    if (_groupIdOf(userId) != null) {
      throw GroupRuleException('User is already in a group');
    }
    final entry = _findInvite(inviteId).value;
    final accepted = entry.invites[inviteId]!.accept(_now());
    entry.group = entry.group.join(userId, accepted);
    entry.invites[inviteId] = accepted;
    _notify();
  }

  @override
  Future<void> declineInvitation(String inviteId) async {
    final entry = _findInvite(inviteId).value;
    entry.invites[inviteId] = entry.invites[inviteId]!.decline(_now());
    _notify();
  }

  @override
  Future<void> removeMember(String actorId, String targetId) async {
    final entry = _entryOf(actorId);
    entry.group = entry.group.removeMember(actorId, targetId);
    _notify();
  }

  @override
  Future<void> changeRole(
      String actorId, String targetId, GroupRole role) async {
    final entry = _entryOf(actorId);
    entry.group = entry.group.changeRole(actorId, targetId, role);
    _notify();
  }

  @override
  Future<void> setMyName(String userId, String? name) async {
    final entry = _entryOf(userId);
    entry.group = entry.group.setName(userId, name);
    _notify();
  }

  @override
  Future<void> deleteGroup(String actorId) async {
    final id = _groupIdOf(actorId);
    if (id == null) throw GroupRuleException('User is not in a group');
    if (!_groups[id]!.group.canDo(actorId, GroupAction.deleteGroup)) {
      throw GroupRuleException('Actor is not allowed to delete the group');
    }
    _groups.remove(id);
    _notify();
  }

  @override
  Future<void> deleteMyData(String userId) async {
    final id = _groupIdOf(userId);
    if (id == null) return;
    if (_groups[id]!.group.roleOf(userId) == GroupRole.owner) {
      await deleteGroup(userId);
    } else {
      await removeMember(userId, userId);
    }
  }
}
