// Width 320 and text scale 2.0: the sign-in, account, consent and "About" screens must not overflow.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/auth/presentation/account_screen.dart';
import 'package:my_app/features/auth/presentation/auth_screens.dart';
import 'package:my_app/features/legal/presentation/legal_screens.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> open(WidgetTester tester, Widget home, {List<Override> overrides = const []}) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpWidget(ProviderScope(
      overrides: overrides,
      child: MaterialApp(theme: AppTheme.light(), home: home),
    ));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
  }

  for (final (name, screen) in const <(String, Widget)>[
    ('consent', ConsentScreen()),
    ('sign in', SignInScreen()),
    ('sign up', SignUpScreen()),
    ('reset', ResetPasswordScreen()),
    ('about', AboutScreen(appName: 'Orario', version: '1.0.0')),
  ]) {
    testWidgets('$name fits', (tester) async => open(tester, screen));
  }

  for (final google in const [false, true]) {
    testWidgets('account and its delete dialog fit (google: $google)', (tester) async {
      final user = AuthUser(uid: 'u', email: 'olena.long.address@example.com', usesGoogle: google);
      await open(
        tester,
        const Scaffold(
          body: SingleChildScrollView(child: Column(children: [AccountSection(), DeleteAccountButton()])),
        ),
        overrides: [authUserProvider.overrideWith((ref) => Stream.value(user))],
      );
      await tester.ensureVisible(find.text(S.deleteAccount));
      await tester.tap(find.text(S.deleteAccount));
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(S.deleteConfirmTitle), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('guest card fits', (tester) async {
    await open(tester, const Scaffold(body: SingleChildScrollView(child: AccountSection())));
  });
}
