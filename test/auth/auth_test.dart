import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/auth/data/firebase_auth_repository.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/auth/domain/auth_validation.dart';
import 'package:my_app/features/auth/presentation/account_screen.dart';
import 'package:my_app/features/auth/presentation/auth_screens.dart';
import 'package:my_app/features/family_group/data/group_providers.dart';
import 'package:my_app/features/family_group/data/in_memory_group_repository.dart';
import 'package:my_app/features/family_group/domain/family_group.dart';

/// In-memory stand-in for Firebase: one account, e-mail "a@b.ua", password "abcdef12".
class FakeAuth implements AuthRepository {
  final _controller = StreamController<AuthUser?>.broadcast();
  AuthUser? _user;
  final calls = <String>[];
  AuthProblem? failWith;

  /// Makes only deleteAccount fail (the rest of the account actions still work).
  AuthProblem? deleteFailWith;

  /// Makes only reauthenticate fail.
  AuthProblem? reauthFailWith;

  @override
  bool get isAvailable => true;

  @override
  AuthUser? get currentUser => _user;

  @override
  Stream<AuthUser?> userChanges() async* {
    yield _user;
    yield* _controller.stream;
  }

  void setUser(AuthUser? u) {
    _user = u;
    _controller.add(u);
  }

  void _maybeFail() {
    final f = failWith;
    if (f != null) throw AuthException(f);
  }

  @override
  Future<void> signUp({required String email, required String password, String? name}) async {
    calls.add('signUp:$email:${name ?? ''}');
    _maybeFail();
    setUser(AuthUser(uid: 'u1', email: cleanEmail(email), displayName: cleanName(name)));
  }

  @override
  Future<void> signIn({required String email, required String password}) async {
    calls.add('signIn:$email');
    _maybeFail();
    if (cleanEmail(email) != 'a@b.ua' || password != 'abcdef12') {
      throw const AuthException(AuthProblem.wrongCredentials);
    }
    setUser(const AuthUser(uid: 'u1', email: 'a@b.ua', displayName: 'Оля', emailVerified: true));
  }

  @override
  Future<void> signInWithGoogle() async {
    calls.add('google');
    _maybeFail();
    setUser(const AuthUser(
      uid: 'g1',
      email: 'g@example.com',
      displayName: 'Гена',
      usesGoogle: true,
      emailVerified: true,
    ));
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    calls.add('reset:$email');
    _maybeFail();
  }

  @override
  Future<void> sendEmailVerification() async => calls.add('verify');

  @override
  Future<void> signOut() async {
    calls.add('signOut');
    setUser(null);
  }

  /// The e-mail account's password is 'abcdef12'; Google needs no password.
  @override
  Future<void> reauthenticate({String? password}) async {
    calls.add('reauth:${password ?? ''}');
    final r = reauthFailWith;
    if (r != null) throw AuthException(r);
    if (_user?.usesGoogle != true && password != 'abcdef12') {
      throw const AuthException(AuthProblem.wrongCredentials);
    }
  }

  @override
  Future<void> deleteAccount() async {
    calls.add('delete');
    final d = deleteFailWith;
    if (d != null) throw AuthException(d);
    setUser(null);
  }
}

Future<void> pumpAuth(WidgetTester tester, FakeAuth fake, String start,
    {List<Override> extra = const []}) async {
  final router = GoRouter(
    initialLocation: start,
    routes: [
      GoRoute(path: '/today', builder: (_, _) => const Scaffold(body: Text('HOME'))),
      GoRoute(
        path: '/account',
        builder: (_, _) => const Scaffold(
          body: SingleChildScrollView(child: Column(children: [AccountSection(), DeleteAccountButton()])),
        ),
      ),
      GoRoute(path: '/auth/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/auth/sign-up', builder: (_, _) => const SignUpScreen()),
      GoRoute(path: '/auth/reset', builder: (_, _) => const ResetPasswordScreen()),
    ],
  );
  addTearDown(router.dispose);
  // Tall enough for the whole form under the large page title.
  await tester.binding.setSurfaceSize(const Size(800, 1200));
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ProviderScope(
    overrides: [authRepositoryProvider.overrideWithValue(fake), ...extra],
    child: MaterialApp.router(routerConfig: router),
  ));
  await tester.pump();
}

/// Group repository that records its group-data deletion into [log].
class _SpyGroups extends InMemoryGroupRepository {
  _SpyGroups(this.log) : super(newId: () => 'inv1');

  final List<String> log;

  @override
  Future<void> deleteMyData(String userId) {
    log.add('groups');
    return super.deleteMyData(userId);
  }
}

void main() {
  group('validation', () {
    test('AuthUser compares by value over all fields', () {
      const a = AuthUser(uid: '1', email: 'a@b.ua', emailVerified: true);
      const b = AuthUser(uid: '1', email: 'a@b.ua', emailVerified: true);
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(const AuthUser(uid: '1', email: 'a@b.ua')));
      expect(a, isNot(const AuthUser(uid: '1', email: 'a@b.ua', emailVerified: true, usesGoogle: true)));
    });

    test('e-mail is trimmed, lower-cased and checked', () {
      expect(cleanEmail('  Olya@Mail.UA '), 'olya@mail.ua');
      for (final bad in ['', 'a', 'a@b', 'a b@c.ua', '@c.ua', 'a@.ua', 'a@c.u']) {
        expect(cleanEmail(bad), isNull, reason: bad);
      }
      expect(emailProblem('x'), AuthProblem.invalidEmail);
      expect(emailProblem('a@b.ua'), isNull);
    });

    test('password: 8 to 128 characters with a letter and a digit', () {
      expect(passwordProblem('abcdef12'), isNull);
      expect(passwordProblem('Пароль123'), isNull); // Cyrillic letters count
      expect(passwordProblem('abc123'), AuthProblem.weakPassword); // short
      expect(passwordProblem('abcdefgh'), AuthProblem.weakPassword); // no digit
      expect(passwordProblem('12345678'), AuthProblem.weakPassword); // no letter
      expect(passwordProblem('a1${'x' * 130}'), AuthProblem.weakPassword); // too long
      expect(confirmProblem('abc', 'abd'), AuthProblem.passwordsDiffer);
      expect(confirmProblem('abc', 'abc'), isNull);
    });

    test('name is optional and limited to 30 characters', () {
      expect(cleanName(null), isNull);
      expect(cleanName('   '), isNull);
      expect(cleanName('  Оля   Іваненко '), 'Оля Іваненко');
      expect(cleanName('я' * 40)!.length, 30);
    });

    test('shown name falls back to the e-mail and avatar to a letter', () {
      expect(const AuthUser(uid: '1', email: 'olya@x.ua').shownName, 'olya');
      expect(const AuthUser(uid: '1', displayName: ' Іра ').shownName, 'Іра');
      expect(avatarLetter(const AuthUser(uid: '1', displayName: 'іра')), 'І');
      expect(avatarLetter(null), '?');
    });
  });

  group('Firebase error mapping', () {
    test('wrong password and unknown e-mail look the same', () {
      for (final c in ['wrong-password', 'user-not-found', 'invalid-credential']) {
        expect(problemForCode(c), AuthProblem.wrongCredentials, reason: c);
      }
      expect(problemForCode('email-already-in-use'), AuthProblem.emailInUse);
      expect(problemForCode('network-request-failed'), AuthProblem.network);
      expect(problemForCode('too-many-requests'), AuthProblem.tooManyRequests);
      expect(problemForCode('something-new'), AuthProblem.unknown);
    });

    test('every problem has a text, except a cancelled sign-in', () {
      for (final p in AuthProblem.values) {
        if (p == AuthProblem.cancelled) {
          expect(authMessage(p), isNull);
        } else {
          expect(authMessage(p), isNotEmpty, reason: p.name);
        }
      }
    });

    test('without Firebase every action says unavailable, sign-out is harmless', () async {
      const repo = UnavailableAuthRepository();
      expect(repo.isAvailable, isFalse);
      expect(await repo.userChanges().first, isNull);
      await repo.signOut();
      await expectLater(
        repo.signIn(email: 'a@b.ua', password: 'abcdef12'),
        throwsA(isA<AuthException>().having((e) => e.problem, 'problem', AuthProblem.unavailable)),
      );
    });
  });

  testWidgets('sign in: checks the form, shows errors, then opens the home screen', (tester) async {
    final fake = FakeAuth();
    await pumpAuth(tester, fake, '/auth/sign-in');

    // Empty form: both fields complain, nothing is sent.
    await tester.tap(find.widgetWithText(FilledButton, S.signInButton));
    await tester.pump();
    expect(find.text(S.authInvalidEmail), findsOneWidget);
    expect(find.text(S.enterPassword), findsOneWidget);
    expect(fake.calls, isEmpty);

    // Wrong password: one neutral message.
    await tester.enterText(find.byType(TextField).at(0), 'a@b.ua');
    await tester.enterText(find.byType(TextField).at(1), 'wrongpass1');
    await tester.tap(find.widgetWithText(FilledButton, S.signInButton));
    await tester.pump();
    await tester.pump();
    expect(find.text(S.authWrongCredentials), findsOneWidget);

    // Right password: leaves the screen.
    await tester.enterText(find.byType(TextField).at(1), 'abcdef12');
    await tester.tap(find.widgetWithText(FilledButton, S.signInButton));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('HOME'), findsOneWidget);
    expect(fake.currentUser?.shownName, 'Оля');
  });

  testWidgets('sign up checks the password rules and creates the account', (tester) async {
    final fake = FakeAuth();
    await pumpAuth(tester, fake, '/auth/sign-up');

    await tester.enterText(find.byType(TextField).at(1), 'olya@mail.ua');
    await tester.enterText(find.byType(TextField).at(2), 'short');
    await tester.enterText(find.byType(TextField).at(3), 'short');
    await tester.tap(find.widgetWithText(FilledButton, S.signUpButton));
    await tester.pump();
    expect(find.text(S.authWeakPassword), findsOneWidget);
    expect(fake.calls, isEmpty);

    await tester.enterText(find.byType(TextField).at(2), 'abcdef12');
    await tester.enterText(find.byType(TextField).at(3), 'abcdef13');
    await tester.tap(find.widgetWithText(FilledButton, S.signUpButton));
    await tester.pump();
    expect(find.text(S.authPasswordsDiffer), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), 'Оля');
    await tester.enterText(find.byType(TextField).at(3), 'abcdef12');
    await tester.tap(find.widgetWithText(FilledButton, S.signUpButton));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(fake.calls, ['signUp:olya@mail.ua:Оля']);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('Google button signs in, and a cancelled sign-in shows no error', (tester) async {
    final fake = FakeAuth();
    await pumpAuth(tester, fake, '/auth/sign-in');

    fake.failWith = AuthProblem.cancelled;
    await tester.tap(find.text(S.continueGoogle));
    await tester.pump();
    await tester.pump();
    expect(find.text(S.authUnknown), findsNothing);
    expect(find.text('HOME'), findsNothing);

    fake.failWith = null;
    await tester.tap(find.text(S.continueGoogle));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(fake.currentUser?.usesGoogle, isTrue);
    expect(find.text('HOME'), findsOneWidget);
  });

  testWidgets('password reset gives the same answer for any address', (tester) async {
    final fake = FakeAuth();
    await pumpAuth(tester, fake, '/auth/reset');

    await tester.enterText(find.byType(TextField), 'bad');
    await tester.tap(find.text(S.resetSend));
    await tester.pump();
    expect(find.text(S.authInvalidEmail), findsOneWidget);
    expect(find.text(S.resetSent), findsNothing);

    await tester.enterText(find.byType(TextField), 'nobody@x.ua');
    await tester.tap(find.text(S.resetSend));
    await tester.pump();
    await tester.pump();
    expect(find.text(S.resetSent), findsOneWidget);
    expect(fake.calls, ['reset:nobody@x.ua']);
  });

  testWidgets('account screen: guest card, then signed-in card with sign-out and delete', (tester) async {
    final fake = FakeAuth();
    await pumpAuth(tester, fake, '/account');

    expect(find.text(S.accountGuest), findsOneWidget);
    expect(find.text(S.signInOrUp), findsOneWidget);
    expect(find.text(S.deleteAccount), findsNothing);

    fake.setUser(const AuthUser(uid: 'u1', email: 'olya@mail.ua', displayName: 'Оля'));
    await tester.pump();
    await tester.pump();
    expect(find.text('Оля'), findsOneWidget);
    expect(find.text('olya@mail.ua'), findsOneWidget);
    expect(find.text(S.verifyEmail), findsOneWidget); // e-mail not confirmed yet

    // Delete asks first; cancelling does nothing.
    await tester.tap(find.text(S.deleteAccount));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(S.deleteConfirmTitle), findsOneWidget);
    await tester.tap(find.text(S.cancel));
    await tester.pump(const Duration(milliseconds: 400));
    expect(fake.calls, isNot(contains('delete')));

    // Delete needing a fresh sign-in shows the message and keeps the account.
    fake.deleteFailWith = AuthProblem.requiresRecentLogin;
    await tester.tap(find.text(S.deleteAccount));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.widgetWithText(FilledButton, S.deleteAccount));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.enterText(find.byKey(const ValueKey('reauth_password')), 'abcdef12');
    await tester.tap(find.byKey(const ValueKey('reauth_confirm')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text(S.authRecentLogin), findsOneWidget);
    expect(fake.currentUser, isNotNull);

    fake.deleteFailWith = null;
    await tester.tap(find.text(S.signOut));
    await tester.pump();
    await tester.pump();
    expect(find.text(S.accountGuest), findsOneWidget);
  });

  group('delete account dialog and group data', () {
    /// Records when the group data is deleted into the same list as the auth calls.
    /// Confirms the first dialog, then types [password] into the second one and confirms it.
    Future<void> confirmWithPassword(WidgetTester tester, String password) async {
      await tester.tap(find.widgetWithText(FilledButton, S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.enterText(find.byKey(const ValueKey('reauth_password')), password);
      await tester.tap(find.byKey(const ValueKey('reauth_confirm')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
    }

    Future<InMemoryGroupRepository> pumpWithGroup(WidgetTester tester, FakeAuth fake,
        {required bool owner, List<String>? log}) async {
      final groups = log == null ? InMemoryGroupRepository(newId: () => 'inv1') : _SpyGroups(log);
      await groups.createGroup(owner ? 'u1' : 'boss');
      if (!owner) {
        final inv = await groups.invite('boss', GroupRole.member);
        await groups.acceptInvitation('u1', inv.id);
      }
      await pumpAuth(tester, fake, '/account', extra: [familyGroupRepositoryProvider.overrideWithValue(groups)]);
      fake.setUser(const AuthUser(uid: 'u1', email: 'olya@mail.ua', displayName: 'Оля'));
      for (var i = 0; i < 4; i++) {
        await tester.pump(const Duration(milliseconds: 50));
      }
      return groups;
    }

    testWidgets('owner is warned the group goes away, and it does', (tester) async {
      final fake = FakeAuth();
      final groups = await pumpWithGroup(tester, fake, owner: true);
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining(S.deleteGroupOwnerNote), findsOneWidget);
      await confirmWithPassword(tester, 'abcdef12');
      expect(fake.calls, contains('delete'));
      expect(await tester.runAsync(() => groups.watchGroupOf('u1').first), isNull);
    });

    testWidgets('owner: when the recent-login check fails, the group stays', (tester) async {
      final fake = FakeAuth();
      final groups = await pumpWithGroup(tester, fake, owner: true);
      fake.reauthFailWith = AuthProblem.requiresRecentLogin;
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      await confirmWithPassword(tester, 'abcdef12');
      expect(await tester.runAsync(() => groups.watchGroupOf('u1').first), isNotNull);
      expect(fake.calls, isNot(contains('delete')));
      expect(fake.currentUser, isNotNull);
      expect(find.text(S.authRecentLogin), findsOneWidget);
    });

    testWidgets('member is told they just leave, and the group stays', (tester) async {
      final fake = FakeAuth();
      final groups = await pumpWithGroup(tester, fake, owner: false);
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining(S.deleteGroupMemberNote), findsOneWidget);
      await confirmWithPassword(tester, 'abcdef12');
      expect(fake.calls, contains('delete'));
      expect(await tester.runAsync(() => groups.watchGroupOf('boss').first), isNotNull);
    });

    testWidgets('order: re-check, then group data, then the account', (tester) async {
      final fake = FakeAuth();
      final groups = await pumpWithGroup(tester, fake, owner: true, log: fake.calls);
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      await confirmWithPassword(tester, 'abcdef12');
      expect(fake.calls, ['reauth:abcdef12', 'groups', 'delete']);
      expect(await tester.runAsync(() => groups.watchGroupOf('u1').first), isNull);
    });

    testWidgets('re-check fails: group intact, account kept, message shown', (tester) async {
      final fake = FakeAuth();
      final groups = await pumpWithGroup(tester, fake, owner: true);
      fake.reauthFailWith = AuthProblem.requiresRecentLogin;
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      await confirmWithPassword(tester, 'abcdef12');
      expect(find.text(S.authRecentLogin), findsOneWidget);
      expect(fake.calls, isNot(contains('delete')));
      expect(await tester.runAsync(() => groups.watchGroupOf('u1').first), isNotNull);
      expect(fake.currentUser, isNotNull);
    });

    testWidgets('wrong password: nothing is deleted and the message says so', (tester) async {
      final fake = FakeAuth();
      final groups = await pumpWithGroup(tester, fake, owner: true);
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      await confirmWithPassword(tester, 'wrongpass1');
      expect(find.text(S.authWrongCredentials), findsOneWidget);
      expect(fake.calls, ['reauth:wrongpass1']);
      expect(await tester.runAsync(() => groups.watchGroupOf('u1').first), isNotNull);
    });

    testWidgets('cancel in the password dialog does nothing', (tester) async {
      final fake = FakeAuth();
      final groups = await pumpWithGroup(tester, fake, owner: true);
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(FilledButton, S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('reauth_password')), findsOneWidget);
      await tester.tap(find.text(S.cancel));
      await tester.pump(const Duration(milliseconds: 400));
      expect(fake.calls, isEmpty);
      expect(await tester.runAsync(() => groups.watchGroupOf('u1').first), isNotNull);
    });

    testWidgets('a Google user deletes without a password dialog', (tester) async {
      final fake = FakeAuth();
      await pumpAuth(tester, fake, '/account');
      fake.setUser(const AuthUser(uid: 'g1', email: 'g@example.com', displayName: 'Гена', usesGoogle: true));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.widgetWithText(FilledButton, S.deleteAccount));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byKey(const ValueKey('reauth_password')), findsNothing);
      expect(fake.calls, ['reauth:', 'delete']);
    });

    testWidgets('without a group the dialog has no group note', (tester) async {
      final fake = FakeAuth();
      await pumpAuth(tester, fake, '/account');
      fake.setUser(const AuthUser(uid: 'u1', email: 'olya@mail.ua', displayName: 'Оля'));
      await tester.pump();
      await tester.pump();
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.textContaining(S.deleteGroupOwnerNote), findsNothing);
      expect(find.textContaining(S.deleteGroupMemberNote), findsNothing);
    });
  });
}
