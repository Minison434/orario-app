// Pictures of the first run, sign-in and "About" screens (package S8).
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/auth/presentation/account_screen.dart';
import 'package:my_app/features/legal/data/consent.dart';
import 'package:my_app/features/legal/presentation/legal_screens.dart';
import 'package:my_app/features/onboarding/data/onboarding.dart';

import 'shot_data.dart';
import 'shot_kit.dart';

void main() {
  final consent = [consentRequiredProvider.overrideWithValue(true)];
  screenShot('s8_consent', route: '/consent', empty: true, overrides: consent);
  screenShot('s8_consent_large', route: '/consent', empty: true, overrides: consent, textScale: 1.3);

  final onboarding = [
    onboardingRequiredProvider.overrideWithValue(true),
    initialOnboardingDoneProvider.overrideWithValue(false),
  ];
  for (var step = 1; step <= 4; step++) {
    screenShot('s8_welcome_$step', route: '/welcome', empty: true, overrides: onboarding,
        prepare: (tester, _) async {
      if (step == 1) {
        await tapShotKey(tester, 'people_plus');
        await tapShotKey(tester, 'people_plus');
        await tapShotKey(tester, 'children');
      }
      for (var i = 1; i < step; i++) {
        await tapShotKey(tester, 'welcome_next');
      }
      if (step == 4) {
        await tester.enterText(find.byKey(const ValueKey('welcome_budget')), '1500');
        await settleShot(tester);
      }
    });
  }

  final shotAuth = [authRepositoryProvider.overrideWithValue(const ShotAuth())];
  screenShot('s8_sign_in', route: '/auth/sign-in', empty: true, overrides: shotAuth);
  screenShot('s8_sign_up_error', route: '/auth/sign-up', empty: true, overrides: shotAuth,
      prepare: (tester, _) async {
    final create = find.widgetWithText(FilledButton, S.signUpButton);
    await tester.ensureVisible(create);
    await tester.tap(create);
    await settleShot(tester);
  });

  const user = AuthUser(uid: 'me', email: 'olena@example.com', displayName: 'Олена');
  final signedIn = [
    ...shotAuth,
    authUserProvider.overrideWith((ref) => Stream.value(user)),
  ];
  Widget account() => const Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.all(16),
            child: Column(children: [AccountSection(), DeleteAccountButton()]),
          ),
        ),
      );
  screenShot('s8_account', home: account, empty: true, overrides: signedIn);
  screenShot('s8_account_delete', home: account, empty: true, overrides: signedIn,
      prepare: (tester, _) async {
    await tester.tap(find.text(S.deleteAccount));
    await settleShot(tester);
  });

  screenShot('s8_about',
      home: () => const AboutScreen(appName: 'Orario', version: '1.0.0'), empty: true);
  screenShot('s8_legal_doc', route: '/legal/privacy', empty: true);
}
