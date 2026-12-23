import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/onboarding/data/onboarding.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('a new person starts with the questions; skipping leads to Today and is remembered',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    late ProviderContainer container;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        onboardingRequiredProvider.overrideWithValue(true),
        initialOnboardingDoneProvider.overrideWithValue(false),
      ],
      child: Builder(builder: (context) {
        container = ProviderScope.containerOf(context);
        return const OrarioApp();
      }),
    ));
    await _settle(tester);

    expect(find.text(S.welcomePeopleTitle), findsOneWidget);
    expect(find.text(S.navToday), findsNothing);

    await tester.tap(find.byKey(const ValueKey('welcome_skip')));
    await _settle(tester);

    expect(find.text(S.welcomePeopleTitle), findsNothing);
    expect(find.text(S.navToday), findsWidgets);
    expect(container.read(onboardingDoneProvider), isTrue);
    expect((await SharedPreferences.getInstance()).getBool('onboarding_done_v1'), isTrue);
  });
}
