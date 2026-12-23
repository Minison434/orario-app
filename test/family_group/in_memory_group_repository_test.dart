import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/family_group/data/in_memory_group_repository.dart';
import 'package:my_app/features/family_group/domain/family_group.dart';
import 'package:my_app/features/family_group/domain/group_repository.dart';

void main() {
  late DateTime now;
  late int counter;
  late InMemoryGroupRepository repo;

  setUp(() {
    now = DateTime(2026, 10, 20, 12);
    counter = 0;
    repo = InMemoryGroupRepository(now: () => now, newId: () => 'id${counter++}');
  });

  Future<String> ownerWithInvite(GroupRole role) async {
    await repo.createGroup('owner');
    final inv = await repo.invite('owner', role);
    return inv.id;
  }

  test('no group at first, created group has the creator as owner', () async {
    expect(await repo.watchGroupOf('a').first, isNull);
    final view = await repo.createGroup('a');
    expect(view.group.ownerId, 'a');
    expect((await repo.watchGroupOf('a').first)!.id, view.id);
  });

  test('a person can be in only one group', () async {
    await repo.createGroup('a');
    expect(() => repo.createGroup('a'), throwsA(isA<GroupRuleException>()));
  });

  test('invited person joins with the invited role', () async {
    final code = await ownerWithInvite(GroupRole.child);
    await repo.acceptInvitation('kid', code);
    final view = (await repo.watchGroupOf('kid').first)!;
    expect(view.group.roleOf('kid'), GroupRole.child);
    expect(view.pendingInvitations, isEmpty);
  });

  test('invitation works once', () async {
    final code = await ownerWithInvite(GroupRole.member);
    await repo.acceptInvitation('m1', code);
    expect(() => repo.acceptInvitation('m2', code), throwsStateError);
  });

  test('expired invitation cannot be accepted', () async {
    final code = await ownerWithInvite(GroupRole.member);
    now = now.add(const Duration(days: 8));
    expect(() => repo.acceptInvitation('m1', code), throwsStateError);
  });

  test('unknown invitation code is refused', () async {
    expect(() => repo.acceptInvitation('m1', 'nope'),
        throwsA(isA<GroupRuleException>()));
  });

  test('only the owner invites and sees pending invitations', () async {
    final code = await ownerWithInvite(GroupRole.member);
    await repo.acceptInvitation('m1', code);
    expect(() => repo.invite('m1', GroupRole.guest),
        throwsA(isA<GroupRuleException>()));
    await repo.invite('owner', GroupRole.guest);
    expect((await repo.watchGroupOf('owner').first)!.pendingInvitations,
        hasLength(1));
    expect((await repo.watchGroupOf('m1').first)!.pendingInvitations, isEmpty);
  });

  test('revoked and declined invitations cannot be accepted', () async {
    await repo.createGroup('owner');
    final a = await repo.invite('owner', GroupRole.guest);
    final b = await repo.invite('owner', GroupRole.guest);
    await repo.revokeInvitation('owner', a.id);
    await repo.declineInvitation(b.id);
    expect(() => repo.acceptInvitation('x', a.id), throwsStateError);
    expect(() => repo.acceptInvitation('x', b.id), throwsStateError);
  });

  test('member leaves, owner cannot leave, owner removes and changes role',
      () async {
    final code = await ownerWithInvite(GroupRole.member);
    await repo.acceptInvitation('m1', code);
    await repo.changeRole('owner', 'm1', GroupRole.guest);
    expect((await repo.watchGroupOf('m1').first)!.group.roleOf('m1'),
        GroupRole.guest);
    expect(() => repo.changeRole('m1', 'm1', GroupRole.member),
        throwsA(isA<GroupRuleException>()));
    expect(() => repo.removeMember('owner', 'owner'),
        throwsA(isA<GroupRuleException>()));
    await repo.removeMember('m1', 'm1');
    expect(await repo.watchGroupOf('m1').first, isNull);
  });

  test('only the owner deletes the group, everybody then has none', () async {
    final code = await ownerWithInvite(GroupRole.member);
    await repo.acceptInvitation('m1', code);
    expect(() => repo.deleteGroup('m1'), throwsA(isA<GroupRuleException>()));
    await repo.deleteGroup('owner');
    expect(await repo.watchGroupOf('owner').first, isNull);
    expect(await repo.watchGroupOf('m1').first, isNull);
  });

  test('watchers get updates', () async {
    final events = <GroupView?>[];
    final sub = repo.watchGroupOf('a').listen(events.add);
    await Future<void>.delayed(Duration.zero);
    await repo.createGroup('a');
    await Future<void>.delayed(Duration.zero);
    await sub.cancel();
    expect(events.first, isNull);
    expect(events.last, isNotNull);
  });

  group('deleteMyData (account deletion)', () {
    test('without a group it does nothing', () async {
      await repo.deleteMyData('nobody');
      expect(await repo.watchGroupOf('nobody').first, isNull);
    });

    test('a member just leaves, the group stays for the others', () async {
      final code = await ownerWithInvite(GroupRole.member);
      await repo.acceptInvitation('m1', code);
      await repo.deleteMyData('m1');
      expect(await repo.watchGroupOf('m1').first, isNull);
      final view = (await repo.watchGroupOf('owner').first)!;
      expect(view.group.roleOf('m1'), isNull);
    });

    test('the owner deletes the group for everybody', () async {
      final code = await ownerWithInvite(GroupRole.child);
      await repo.acceptInvitation('kid', code);
      await repo.deleteMyData('owner');
      expect(await repo.watchGroupOf('owner').first, isNull);
      expect(await repo.watchGroupOf('kid').first, isNull);
    });
  });
}
