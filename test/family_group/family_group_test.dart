import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/family_group/domain/family_group.dart';

final _t0 = DateTime.utc(2026, 10, 20, 12);

Invitation _invite({GroupRole role = GroupRole.member, Duration? ttl}) =>
    Invitation.create(id: 'i1', role: role, createdAt: _t0, ttl: ttl);

FamilyGroup _group() => FamilyGroup.create('owner');

/// Group with one member of each non-owner role: m, g, c.
FamilyGroup _full() {
  var g = _group();
  for (final (id, role) in [('m', GroupRole.member), ('g', GroupRole.guest), ('c', GroupRole.child)]) {
    final inv = Invitation.create(id: 'inv-$id', role: role, createdAt: _t0).accept(_t0);
    g = g.join(id, inv);
  }
  return g;
}

void main() {
  memberNameDomainTests();
  group('permission matrix', () {
    const owner = {
      GroupAction.viewPlan, GroupAction.viewShopping, GroupAction.markPurchased,
      GroupAction.editPlan, GroupAction.editBudget, GroupAction.invite,
      GroupAction.manageMembers, GroupAction.deleteGroup,
    };
    const member = {
      GroupAction.viewPlan, GroupAction.viewShopping, GroupAction.markPurchased,
      GroupAction.editPlan, GroupAction.editBudget, GroupAction.leaveGroup,
    };
    const guest = {GroupAction.viewPlan, GroupAction.viewShopping, GroupAction.leaveGroup};
    const child = {
      GroupAction.viewPlan, GroupAction.viewShopping, GroupAction.markPurchased,
      GroupAction.leaveGroup,
    };
    final expected = {
      GroupRole.owner: owner,
      GroupRole.member: member,
      GroupRole.guest: guest,
      GroupRole.child: child,
    };

    for (final role in GroupRole.values) {
      for (final action in GroupAction.values) {
        test('${role.name} / ${action.name}', () {
          expect(can(role, action), expected[role]!.contains(action));
        });
      }
    }

    test('only the owner can invite', () {
      for (final role in GroupRole.values) {
        expect(can(role, GroupAction.invite), role == GroupRole.owner);
      }
    });

    test('the child changes nothing in the plan and the budget', () {
      expect(can(GroupRole.child, GroupAction.editPlan), isFalse);
      expect(can(GroupRole.child, GroupAction.editBudget), isFalse);
      expect(can(GroupRole.child, GroupAction.markPurchased), isTrue);
    });
  });

  group('Invitation', () {
    test('starts pending, default lifetime is 7 days', () {
      final i = _invite();
      expect(i.statusAt(_t0), InviteStatus.pending);
      expect(i.statusAt(_t0.add(const Duration(days: 7) - const Duration(seconds: 1))), InviteStatus.pending);
      expect(i.statusAt(_t0.add(const Duration(days: 7))), InviteStatus.expired);
    });

    test('custom lifetime', () {
      final i = _invite(ttl: const Duration(hours: 1));
      expect(i.statusAt(_t0.add(const Duration(minutes: 59))), InviteStatus.pending);
      expect(i.statusAt(_t0.add(const Duration(hours: 1))), InviteStatus.expired);
    });

    test('the owner role can not be invited, a lifetime must be positive', () {
      expect(() => _invite(role: GroupRole.owner), throwsArgumentError);
      expect(() => _invite(ttl: Duration.zero), throwsArgumentError);
      expect(() => _invite(ttl: const Duration(hours: -1)), throwsArgumentError);
    });

    test('accept, decline and revoke from pending; the old object is not changed', () {
      final i = _invite();
      expect(i.accept(_t0).statusAt(_t0), InviteStatus.accepted);
      expect(i.decline(_t0).statusAt(_t0), InviteStatus.declined);
      expect(i.revoke(_t0).statusAt(_t0), InviteStatus.revoked);
      expect(i.statusAt(_t0), InviteStatus.pending);
    });

    test('an expired invitation can not be accepted, and keeps its role and id', () {
      final i = _invite(role: GroupRole.child);
      final late = _t0.add(const Duration(days: 8));
      expect(() => i.accept(late), throwsStateError);
      expect(i.role, GroupRole.child);
      expect(i.id, 'i1');
    });

    test('a finished invitation can not change again', () {
      final accepted = _invite().accept(_t0);
      expect(() => accepted.accept(_t0), throwsStateError);
      expect(() => accepted.decline(_t0), throwsStateError);
      expect(() => accepted.revoke(_t0), throwsStateError);
      final revoked = _invite().revoke(_t0);
      expect(() => revoked.accept(_t0), throwsStateError);
    });

    test('a status stays after the lifetime ended (only pending expires)', () {
      final accepted = _invite().accept(_t0);
      expect(accepted.statusAt(_t0.add(const Duration(days: 30))), InviteStatus.accepted);
    });
  });

  group('FamilyGroup', () {
    test('create: one owner', () {
      final g = _group();
      expect(g.members.length, 1);
      expect(g.roleOf('owner'), GroupRole.owner);
      expect(g.ownerId, 'owner');
      expect(g.roleOf('nobody'), isNull);
    });

    test('create rejects an empty id', () {
      expect(() => FamilyGroup.create(''), throwsArgumentError);
    });

    test('the constructor needs exactly one owner and unique ids', () {
      expect(() => FamilyGroup(const []), throwsArgumentError);
      expect(
        () => FamilyGroup(const [GroupMember('a', GroupRole.member)]),
        throwsArgumentError,
      );
      expect(
        () => FamilyGroup(const [GroupMember('a', GroupRole.owner), GroupMember('b', GroupRole.owner)]),
        throwsArgumentError,
      );
      expect(
        () => FamilyGroup(const [GroupMember('a', GroupRole.owner), GroupMember('a', GroupRole.guest)]),
        throwsArgumentError,
      );
      expect(
        () => FamilyGroup(const [GroupMember('a', GroupRole.owner), GroupMember('', GroupRole.guest)]),
        throwsArgumentError,
      );
    });

    test('join with an accepted invitation gives the invited role', () {
      final inv = _invite(role: GroupRole.child).accept(_t0);
      final g = _group().join('kid', inv);
      expect(g.roleOf('kid'), GroupRole.child);
      expect(g.members.length, 2);
    });

    test('join needs an accepted invitation and a new person', () {
      expect(() => _group().join('x', _invite()), throwsStateError);
      expect(() => _group().join('x', _invite().decline(_t0)), throwsStateError);
      final inv = _invite().accept(_t0);
      expect(() => _group().join('owner', inv), throwsStateError);
      expect(() => _group().join('', inv), throwsArgumentError);
      final g = _group().join('x', inv);
      expect(() => g.join('x', inv), throwsStateError);
    });

    test('the group is not changed in place', () {
      final g = _group();
      g.join('x', _invite().accept(_t0));
      expect(g.members.length, 1);
    });

    test('the owner removes any non-owner', () {
      final g = _full().removeMember('owner', 'c');
      expect(g.roleOf('c'), isNull);
      expect(g.members.length, 3);
    });

    test('others can not remove anybody', () {
      for (final actor in ['m', 'g', 'c']) {
        final other = actor == 'm' ? 'g' : 'm'; // removing yourself is leaving, tested below
        expect(() => _full().removeMember(actor, other), throwsA(isA<GroupRuleException>()), reason: actor);
      }
    });

    test('an outsider can not remove anybody, an unknown target is an error', () {
      expect(() => _full().removeMember('stranger', 'm'), throwsA(isA<GroupRuleException>()));
      expect(() => _full().removeMember('owner', 'stranger'), throwsA(isA<GroupRuleException>()));
    });

    test('the owner can not be removed or leave', () {
      expect(() => _full().removeMember('owner', 'owner'), throwsA(isA<GroupRuleException>()));
      expect(() => _full().removeMember('m', 'owner'), throwsA(isA<GroupRuleException>()));
    });

    test('a member, guest or child can leave', () {
      for (final id in ['m', 'g', 'c']) {
        final g = _full().removeMember(id, id);
        expect(g.roleOf(id), isNull, reason: id);
        expect(g.members.length, 3);
      }
    });

    test('the owner changes a role', () {
      final g = _full().changeRole('owner', 'g', GroupRole.member);
      expect(g.roleOf('g'), GroupRole.member);
      expect(g.roleOf('m'), GroupRole.member);
      expect(g.members.length, 4);
    });

    test('changeRole: only the owner, never to or from owner', () {
      expect(() => _full().changeRole('m', 'g', GroupRole.member), throwsA(isA<GroupRuleException>()));
      expect(() => _full().changeRole('owner', 'm', GroupRole.owner), throwsA(isA<GroupRuleException>()));
      expect(() => _full().changeRole('owner', 'owner', GroupRole.member), throwsA(isA<GroupRuleException>()));
      expect(() => _full().changeRole('owner', 'stranger', GroupRole.guest), throwsA(isA<GroupRuleException>()));
      expect(() => _full().changeRole('stranger', 'm', GroupRole.guest), throwsA(isA<GroupRuleException>()));
    });

    test('canDo: outsiders can do nothing', () {
      final g = _full();
      expect(g.canDo('stranger', GroupAction.viewPlan), isFalse);
      expect(g.canDo('c', GroupAction.editPlan), isFalse);
      expect(g.canDo('c', GroupAction.markPurchased), isTrue);
      expect(g.canDo('owner', GroupAction.invite), isTrue);
    });

    test('the member list can not be edited from outside', () {
      final g = _group();
      expect(() => g.members.add(const GroupMember('z', GroupRole.guest)), throwsUnsupportedError);
    });
  });
}

void memberNameDomainTests() {
  group('member name', () {
    FamilyGroup full() => FamilyGroup(const [
          GroupMember('o', GroupRole.owner),
          GroupMember('k', GroupRole.child),
        ]);
    test('normalize trims, empties to null, rejects long and control characters', () {
      expect(normalizeMemberName('  Оксана '), 'Оксана');
      expect(normalizeMemberName('   '), isNull);
      expect(normalizeMemberName(null), isNull);
      expect(normalizeMemberName('я' * 30), 'я' * 30);
      expect(() => normalizeMemberName('я' * 31), throwsA(isA<GroupRuleException>()));
      expect(() => normalizeMemberName('a\nb'), throwsA(isA<GroupRuleException>()));
    });
    test('a member sets, keeps through a role change, and clears the own name', () {
      var g = full().setName('k', 'Тимко');
      expect(g.members.firstWhere((m) => m.userId == 'k').name, 'Тимко');
      g = g.changeRole('o', 'k', GroupRole.guest);
      expect(g.members.firstWhere((m) => m.userId == 'k').name, 'Тимко');
      g = g.setName('k', '');
      expect(g.members.firstWhere((m) => m.userId == 'k').name, isNull);
      expect(g.members.firstWhere((m) => m.userId == 'o').name, isNull);
    });
    test('a stranger can not set a name', () {
      expect(() => full().setName('x', 'Х'), throwsA(isA<GroupRuleException>()));
    });
  });
}
