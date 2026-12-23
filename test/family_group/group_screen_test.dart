import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/budget/domain/budget_store.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
import 'package:my_app/core/l10n/s_s9a.dart';
import 'package:my_app/features/planner/domain/plan_store.dart';
import 'package:my_app/features/shopping/domain/checked_store.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:my_app/features/family_group/data/group_providers.dart';
import 'package:my_app/features/family_group/data/in_memory_group_repository.dart';
import 'package:my_app/features/family_group/domain/family_group.dart';
import 'package:my_app/features/family_group/presentation/group_screen.dart';

/// Switches the cloud on; the screen itself never reads the shared stores.
class _FakeFactory implements GroupDataFactory {
  @override
  PlanStore plan(String groupId) => const BlockedPlanStore();

  @override
  BudgetStore budget(String groupId) => const BlockedBudgetStore();

  @override
  CheckedStore checked(String groupId) => const BlockedCheckedStore();
}

Widget _app(InMemoryGroupRepository repo, {String? uid = 'me', bool cloud = true}) => ProviderScope(
      overrides: [
        if (cloud) groupDataFactoryProvider.overrideWithValue(_FakeFactory()),
        familyGroupRepositoryProvider.overrideWithValue(repo),
        authUserProvider.overrideWith(
          (ref) => Stream.value(uid == null ? null : AuthUser(uid: uid)),
        ),
      ],
      child: const MaterialApp(home: GroupScreen()),
    );

void closedTests() {
  for (final uid in [null, 'me']) {
    testWidgets('without the cloud there is nothing to create or join ($uid)', (tester) async {
      await tester.pumpWidget(_app(InMemoryGroupRepository(), uid: uid, cloud: false));
      await tester.pumpAndSettle();
      expect(find.text(SS9a.groupSoon), findsOneWidget);
      expect(find.text(S.groupCreate), findsNothing);
      expect(find.text(S.groupJoin), findsNothing);
      expect(find.text(S.signInOrUp), findsNothing);
      expect(find.byType(TextField), findsNothing);
    });
  }
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  closedTests();
  orderTests();
  memberNameTests();
  myNameScreenTests();
  testWidgets('guest is asked to sign in', (tester) async {
    await tester.pumpWidget(_app(InMemoryGroupRepository(), uid: null));
    await tester.pumpAndSettle();
    expect(find.text(S.groupNeedAccount), findsOneWidget);
    expect(find.text(S.groupCreate), findsNothing);
  });

  testWidgets('create a group, invite, see the code, then delete the group', (tester) async {
    final repo = InMemoryGroupRepository();
    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.tap(find.text(S.groupCreate));
    await tester.pumpAndSettle();
    expect(find.text(S.groupYou), findsOneWidget);
    expect(find.text(S.groupInviteButton), findsOneWidget);

    await tester.ensureVisible(find.text(S.groupInviteButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.groupInviteButton));
    await tester.pumpAndSettle();
    expect(find.text(S.groupInviteCode), findsOneWidget);
    expect(find.text(S.groupPending), findsOneWidget);

    await tester.scrollUntilVisible(find.byIcon(Icons.delete_outline_rounded), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.byIcon(Icons.delete_outline_rounded));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.groupConfirm));
    await tester.pumpAndSettle();
    expect(find.text(S.groupCreate), findsOneWidget);
  });

  testWidgets('join by code shows the invited role; wrong code shows a message', (tester) async {
    final repo = InMemoryGroupRepository();
    await repo.createGroup('boss');
    final inv = await repo.invite('boss', GroupRole.child);

    await tester.pumpWidget(_app(repo));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextField), 'wrong');
    await tester.ensureVisible(find.text(S.groupJoin));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.groupJoin));
    await tester.pumpAndSettle();
    expect(find.text(S.groupErrorCode), findsOneWidget);

    await tester.enterText(find.byType(TextField), inv.id);
    await tester.ensureVisible(find.text(S.groupJoin));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.groupJoin));
    await tester.pumpAndSettle();
    expect(find.textContaining(S.roleChild), findsWidgets);
    // A child cannot invite, but can leave.
    expect(find.text(S.groupInviteButton), findsNothing);
    expect(find.text(S.groupLeave), findsOneWidget);
  });
}

void orderTests() {
  test('the owner is listed first whatever the storage order', () {
    final list = membersOwnerFirst(const [
      GroupMember('a', GroupRole.member),
      GroupMember('b', GroupRole.owner),
      GroupMember('c', GroupRole.child),
    ]);
    expect(list.map((m) => m.userId), ['b', 'a', 'c']);
  });
}

void memberNameTests() {
  test('a member title is the own name, "You", or a number', () {
    var n = 0;
    int next() => ++n;
    expect(memberTitle(const GroupMember('a', GroupRole.owner), 'a', next), S.groupYou);
    expect(memberTitle(const GroupMember('a', GroupRole.owner, name: 'Оксана'), 'a', next),
        'Оксана (${S.groupYou})');
    expect(memberTitle(const GroupMember('b', GroupRole.child, name: 'Тимко'), 'a', next), 'Тимко');
    expect(memberTitle(const GroupMember('c', GroupRole.guest), 'a', next), S.groupMemberN(1));
    expect(memberTitle(const GroupMember('d', GroupRole.guest), 'a', next), S.groupMemberN(2));
  });
}

void myNameScreenTests() {
  testWidgets('the owner sets and clears their own name from the list', (tester) async {
    await tester.pumpWidget(_app(InMemoryGroupRepository()));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.groupCreate));
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.edit_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Оксана');
    await tester.tap(find.text(S.groupMyNameSave));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text('Оксана (${S.groupYou})'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.edit_rounded));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text(S.groupMyNameSave));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.text(S.groupYou), findsOneWidget);
  });
}
