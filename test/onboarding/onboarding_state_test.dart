import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/onboarding/data/onboarding.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('loadOnboardingDone', () {
    test('a brand new install has not done it', () async {
      SharedPreferences.setMockInitialValues({});
      expect(await loadOnboardingDone(), isFalse);
    });

    test('a person who accepted the documents before is not new, and it is remembered', () async {
      SharedPreferences.setMockInitialValues({'legal_accepted_version': '2026-10-01'});
      expect(await loadOnboardingDone(), isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('onboarding_done_v1'), isTrue);
    });

    test('a saved answer wins', () async {
      SharedPreferences.setMockInitialValues({'onboarding_done_v1': false, 'legal_accepted_version': 'x'});
      expect(await loadOnboardingDone(), isFalse);
      SharedPreferences.setMockInitialValues({'onboarding_done_v1': true});
      expect(await loadOnboardingDone(), isTrue);
    });
  });

  test('finish is remembered', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer(overrides: [initialOnboardingDoneProvider.overrideWithValue(false)]);
    addTearDown(c.dispose);
    expect(c.read(onboardingDoneProvider), isFalse);
    await c.read(onboardingDoneProvider.notifier).finish();
    expect(c.read(onboardingDoneProvider), isTrue);
    expect((await SharedPreferences.getInstance()).getBool('onboarding_done_v1'), isTrue);
  });

  test('the questions are off by default (tests are not stopped by them)', () {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(c.read(onboardingRequiredProvider), isFalse);
    expect(c.read(onboardingDoneProvider), isTrue);
  });
}
