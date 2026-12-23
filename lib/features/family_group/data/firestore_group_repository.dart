import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

import '../domain/family_group.dart';
import '../domain/group_repository.dart';
import 'group_locator.dart';
import 'invite_code.dart';

/// Group storage in Cloud Firestore, laid out as in docs/firestore-model.md
/// and guarded by firestore.rules (the server is the judge, this class only
/// builds requests that the rules accept and maps refusals to domain errors).
class FirestoreGroupRepository implements FamilyGroupRepository {
  FirestoreGroupRepository({
    FirebaseFirestore? db,
    GroupLocator? locator,
    DateTime Function()? now,
  })  : _db = db ?? FirebaseFirestore.instance,
        _locator = locator ?? FirestoreGroupLocator(db),
        _now = now ?? DateTime.now;

  final FirebaseFirestore _db;
  final GroupLocator _locator;
  final DateTime Function() _now;
  final StreamController<void> _pointerChanged = StreamController<void>.broadcast();

  static const _inviteTtl = Duration(days: 7);

  DocumentReference<Map<String, dynamic>> _group(String g) => _db.collection('groups').doc(g);
  CollectionReference<Map<String, dynamic>> _members(String g) => _group(g).collection('members');
  CollectionReference<Map<String, dynamic>> _invites(String g) => _group(g).collection('invites');

  /// Turns the server's refusals into the errors the screens already handle.
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on FirebaseException catch (e) {
      switch (e.code) {
        case 'permission-denied':
          throw GroupRuleException('Not allowed');
        case 'unavailable':
        case 'network-request-failed':
        case 'deadline-exceeded':
          throw const GroupUnavailableException();
        default:
          rethrow;
      }
    }
  }

  Future<String> _groupIdOrThrow(String userId) async {
    final g = await _locator.read(userId);
    if (g == null) throw GroupRuleException('User is not in a group');
    return g;
  }

  Future<void> _setPointer(String userId, String? groupId) async {
    if (groupId == null) {
      await _locator.clear(userId);
    } else {
      await _locator.write(userId, groupId);
    }
    _pointerChanged.add(null);
  }

  GroupRole? _roleFrom(Object? raw) {
    for (final r in GroupRole.values) {
      if (r.name == raw) return r;
    }
    return null;
  }

  // ---- reading -----------------------------------------------------------

  @override
  Stream<GroupView?> watchGroupOf(String userId) {
    late final StreamController<GroupView?> controller;
    StreamSubscription<void>? pointerSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? membersSub;
    StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? invitesSub;
    var generation = 0;

    Future<void> detach() async {
      await membersSub?.cancel();
      await invitesSub?.cancel();
      membersSub = null;
      invitesSub = null;
    }

    Future<void> attach() async {
      final my = ++generation;
      await detach();
      String? stored;
      try {
        stored = await _locator.read(userId);
      } on FirebaseException catch (_) {
        if (my == generation && !controller.isClosed) {
          controller.addError(const GroupUnavailableException());
        }
        return;
      }
      if (my != generation || controller.isClosed) return;
      if (stored == null) {
        controller.add(null);
        return;
      }
      final groupId = stored;

      var memberDocs = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
      var pending = <Invitation>[];
      // Whether the last members snapshot came from the local cache.
      var membersFromCache = false;

      void emit() {
        if (my != generation || controller.isClosed) return;
        final members = <GroupMember>[];
        for (final d in memberDocs) {
          final role = _roleFrom(d.data()['role']);
          if (role != null) {
            final rawName = d.data()['name'];
            String? name;
            if (rawName is String) {
              try {
                name = normalizeMemberName(rawName);
              } on GroupRuleException {
                name = null;
              }
            }
            members.add(GroupMember(d.id, role, name: name));
          }
        }
        // Not a member (any more): the group is gone or the person was removed.
        if (!members.any((m) => m.userId == userId)) {
          // A cached answer may be stale: wait for the server before giving up.
          if (membersFromCache) return;
          _setPointer(userId, null);
          return;
        }
        try {
          final group = FamilyGroup(members);
          final isOwner = group.canDo(userId, GroupAction.invite);
          controller.add(GroupView(
            id: groupId,
            group: group,
            pendingInvitations: isOwner ? pending : const [],
          ));
        } on ArgumentError catch (e, s) {
          controller.addError(e, s);
        }
      }

      void membersFailed(Object e) {
        if (my != generation || controller.isClosed) return;
        if (e is FirebaseException && e.code == 'permission-denied') {
          // Reads are refused once the person is no longer in the group.
          _setPointer(userId, null);
        } else {
          // Keep the pointer: the group may still be there, just unreachable now.
          controller.addError(const GroupUnavailableException());
        }
      }

      membersSub = _members(groupId).snapshots(includeMetadataChanges: true).listen((snap) {
        memberDocs = snap.docs;
        membersFromCache = snap.metadata.isFromCache;
        final owner = _roleFrom(
              snap.docs.where((d) => d.id == userId).map((d) => d.data()['role']).firstOrNull,
            ) ==
            GroupRole.owner;
        if (owner && invitesSub == null) {
          invitesSub = _invites(groupId).where('status', isEqualTo: 'pending').snapshots().listen(
            (inv) {
              pending = _pendingFrom(groupId, inv.docs);
              emit();
            },
            onError: (Object e) {}, // Only the owner may list; others just see none.
          );
        } else if (!owner && invitesSub != null) {
          invitesSub?.cancel();
          invitesSub = null;
          pending = [];
        }
        emit();
      }, onError: membersFailed);
    }

    controller = StreamController<GroupView?>(
      onListen: () {
        attach();
        pointerSub = _pointerChanged.stream.listen((_) => attach());
      },
      onCancel: () async {
        generation++;
        await pointerSub?.cancel();
        await detach();
      },
    );
    return controller.stream;
  }

  List<Invitation> _pendingFrom(String groupId, List<QueryDocumentSnapshot<Map<String, dynamic>>> docs) {
    final now = _now();
    final result = <Invitation>[];
    for (final d in docs) {
      final data = d.data();
      final role = _roleFrom(data['role']);
      final expires = (data['expiresAt'] as Timestamp?)?.toDate();
      // The creation time is still empty for a moment right after writing.
      final created = (data['createdAt'] as Timestamp?)?.toDate() ?? now;
      if (role == null || role == GroupRole.owner || expires == null) continue;
      if (!expires.isAfter(now) || !expires.isAfter(created)) continue;
      result.add(Invitation.create(
        id: makeInviteCode(groupId, d.id),
        role: role,
        createdAt: created,
        ttl: expires.difference(created),
      ));
    }
    return result;
  }

  // ---- changing ----------------------------------------------------------

  @override
  Future<GroupView> createGroup(String userId) => _guard(() async {
        if (await _locator.read(userId) != null) {
          throw GroupRuleException('User is already in a group');
        }
        final ref = _db.collection('groups').doc();
        final batch = _db.batch();
        batch.set(ref, {'ownerId': userId, 'createdAt': FieldValue.serverTimestamp()});
        batch.set(ref.collection('members').doc(userId), {'role': GroupRole.owner.name});
        await batch.commit();
        await _setPointer(userId, ref.id);
        return GroupView(id: ref.id, group: FamilyGroup.create(userId));
      });

  @override
  Future<Invitation> invite(String actorId, GroupRole role) => _guard(() async {
        if (role == GroupRole.owner) throw GroupRuleException('Owner cannot be invited');
        final g = await _groupIdOrThrow(actorId);
        final ref = _invites(g).doc();
        final now = _now();
        await ref.set({
          'role': role.name,
          'createdAt': FieldValue.serverTimestamp(),
          'expiresAt': Timestamp.fromDate(now.add(_inviteTtl)),
          'status': 'pending',
          'invitedBy': actorId,
        });
        return Invitation.create(
          id: makeInviteCode(g, ref.id),
          role: role,
          createdAt: now,
          ttl: _inviteTtl,
        );
      });

  @override
  Future<void> revokeInvitation(String actorId, String inviteId) => _guard(() async {
        final code = parseInviteCode(inviteId);
        if (code == null) throw GroupRuleException('Invitation not found');
        await _invites(code.groupId).doc(code.inviteId).update({'status': 'revoked'});
      });

  @override
  Future<void> acceptInvitation(String userId, String inviteId) => _guard(() async {
        final code = parseInviteCode(inviteId);
        if (code == null) throw GroupRuleException('Invitation not found');
        if (await _locator.read(userId) != null) {
          throw GroupRuleException('User is already in a group');
        }
        final inviteRef = _invites(code.groupId).doc(code.inviteId);
        final snap = await inviteRef.get();
        final data = snap.data();
        if (!snap.exists || data == null) throw GroupRuleException('Invitation not found');
        final role = _roleFrom(data['role']);
        final expires = (data['expiresAt'] as Timestamp?)?.toDate();
        if (role == null || role == GroupRole.owner) throw GroupRuleException('Invalid invitation');
        if (data['status'] != 'pending' || expires == null || !expires.isAfter(_now())) {
          throw StateError('Invitation is not pending');
        }
        // One batch: the invitation becomes accepted and the member is created.
        final batch = _db.batch();
        batch.update(inviteRef, {'status': 'accepted', 'acceptedBy': userId});
        batch.set(_members(code.groupId).doc(userId), {'role': role.name, 'inviteId': code.inviteId});
        await batch.commit();
        await _setPointer(userId, code.groupId);
      });

  @override
  Future<void> declineInvitation(String inviteId) => _guard(() async {
        final code = parseInviteCode(inviteId);
        if (code == null) throw GroupRuleException('Invitation not found');
        await _invites(code.groupId).doc(code.inviteId).update({'status': 'declined'});
      });

  @override
  Future<void> removeMember(String actorId, String targetId) => _guard(() async {
        final g = await _groupIdOrThrow(actorId);
        await _members(g).doc(targetId).delete();
        if (actorId == targetId) await _setPointer(actorId, null);
      });

  @override
  Future<void> changeRole(String actorId, String targetId, GroupRole role) => _guard(() async {
        if (role == GroupRole.owner) throw GroupRuleException('Cannot change role to owner');
        final g = await _groupIdOrThrow(actorId);
        await _members(g).doc(targetId).update({'role': role.name});
      });

  @override
  Future<void> setMyName(String userId, String? name) => _guard(() async {
        final clean = normalizeMemberName(name);
        final g = await _groupIdOrThrow(userId);
        await _members(g).doc(userId).update({'name': clean ?? FieldValue.delete()});
      });

  @override
  Future<void> deleteGroup(String actorId) => _guard(() async {
        final g = await _groupIdOrThrow(actorId);
        // Firestore does not delete nested collections: clear them first.
        for (final name in ['plan', 'budget', 'shopping', 'invites']) {
          final docs = await _group(g).collection(name).get();
          for (final d in docs.docs) {
            await d.reference.delete();
          }
        }
        final members = await _members(g).get();
        for (final d in members.docs.where((d) => d.id != actorId)) {
          await d.reference.delete();
        }
        // The owner document goes away together with the group.
        final batch = _db.batch();
        batch.delete(_members(g).doc(actorId));
        batch.delete(_group(g));
        await batch.commit();
        await _setPointer(actorId, null);
      });

  @override
  Future<void> deleteMyData(String userId) => _guard(() async {
        final g = await _locator.read(userId);
        if (g == null) return;
        final me = await _members(g).doc(userId).get();
        if (_roleFrom(me.data()?['role']) == GroupRole.owner) {
          await deleteGroup(userId);
        } else {
          if (me.exists) await _members(g).doc(userId).delete();
          await _setPointer(userId, null);
        }
      });
}
