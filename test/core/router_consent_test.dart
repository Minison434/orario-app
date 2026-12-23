import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_r1.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/router/app_router.dart';
import 'package:my_app/features/collections/presentation/collection_screen.dart';
import 'package:my_app/features/legal/data/consent.dart';
import 'package:my_app/features/onboarding/data/onboarding.dart';
import 'package:my_app/features/own_recipes/presentation/add_recipe_screen.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Gate flows: an address asked for before consent (and the first-run
/// questions) opens once the person reaches Today.
void main() {
  Future<GoRouter> pumpGate(
    WidgetTester tester, {
    required ProviderContainer container,
  }) async {
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final router = container.read(routerProvider);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    return router;
  }

  testWidgets('consent only: address before consent opens after accepting, and back works', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      consentRequiredProvider.overrideWithValue(true),
    ]);
    addTearDown(container.dispose);
    final router = await pumpGate(tester, container: container);

    expect(find.text(S.consentAccept), findsOneWidget);
    router.go('/add-recipe?url=https%3A%2F%2Fexample.com');
    await tester.pumpAndSettle();
    expect(find.text(S.consentAccept), findsOneWidget);
    expect(find.text(SR1.addRecipe), findsNothing);

    await tester.tap(find.text(S.consentAccept));
    await tester.pumpAndSettle();
    expect(find.text(SR1.addRecipe), findsOneWidget);
    expect(tester.widget<AddRecipeScreen>(find.byType(AddRecipeScreen)).initialUrl, 'https://example.com');
    expect(router.canPop(), isTrue);
  });

  testWidgets('consent and onboarding: address waits for the questions and opens after skipping', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      baseSeedProvider.overrideWith((ref) => const SeedData(ingredients: {}, recipes: [], prices: [])),
      consentRequiredProvider.overrideWithValue(true),
      onboardingRequiredProvider.overrideWithValue(true),
      initialOnboardingDoneProvider.overrideWithValue(false),
    ]);
    addTearDown(container.dispose);
    final router = await pumpGate(tester, container: container);

    router.go('/collections/abc');
    await tester.pumpAndSettle();
    expect(find.text(S.consentAccept), findsOneWidget);

    await tester.tap(find.text(S.consentAccept));
    await tester.pumpAndSettle();
    expect(find.text(S.welcomePeopleTitle), findsOneWidget);
    expect(find.text(SR1.collection), findsNothing);

    await tester.tap(find.byKey(const ValueKey('welcome_skip')));
    await tester.pumpAndSettle();
    expect(find.text(S.welcomePeopleTitle), findsNothing);
    expect(find.text(SR1.collection), findsOneWidget);
    expect(tester.widget<CollectionScreen>(find.byType(CollectionScreen)).collectionId, 'abc');
  });

  testWidgets('consent only, address pushed (Share menu way): one add-recipe screen after accepting', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      consentRequiredProvider.overrideWithValue(true),
    ]);
    addTearDown(container.dispose);
    final router = await pumpGate(tester, container: container);

    expect(find.text(S.consentAccept), findsOneWidget);
    unawaited(router.push('/add-recipe?url=https%3A%2F%2Fexample.com'));
    await tester.pumpAndSettle();
    expect(find.text(S.consentAccept), findsOneWidget);

    await tester.tap(find.text(S.consentAccept));
    await tester.pumpAndSettle();
    expect(find.byType(AddRecipeScreen), findsOneWidget);
    expect(tester.widget<AddRecipeScreen>(find.byType(AddRecipeScreen)).initialUrl, 'https://example.com');
    expect(find.text(S.consentAccept), findsNothing);
    expect(router.canPop(), isTrue);
  });

  testWidgets('consent and onboarding, address pushed (Share menu way): one add-recipe screen after skipping', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      consentRequiredProvider.overrideWithValue(true),
      onboardingRequiredProvider.overrideWithValue(true),
      initialOnboardingDoneProvider.overrideWithValue(false),
    ]);
    addTearDown(container.dispose);
    final router = await pumpGate(tester, container: container);

    unawaited(router.push('/add-recipe?url=https%3A%2F%2Fexample.com'));
    await tester.pumpAndSettle();
    expect(find.text(S.consentAccept), findsOneWidget);

    await tester.tap(find.text(S.consentAccept));
    await tester.pumpAndSettle();
    expect(find.text(S.welcomePeopleTitle), findsOneWidget);
    expect(find.byType(AddRecipeScreen), findsNothing);

    await tester.tap(find.byKey(const ValueKey('welcome_skip')));
    await tester.pumpAndSettle();
    expect(find.text(S.welcomePeopleTitle), findsNothing);
    expect(find.byType(AddRecipeScreen), findsOneWidget);
    expect(tester.widget<AddRecipeScreen>(find.byType(AddRecipeScreen)).initialUrl, 'https://example.com');
    expect(find.text(S.consentAccept), findsNothing);
    expect(router.canPop(), isTrue);
  });

  testWidgets('no pending address: after consent the person lands on Today only', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      consentRequiredProvider.overrideWithValue(true),
      // Today is what opens: its skeleton pulses until the catalogue is there.
      baseSeedProvider.overrideWith((ref) => const SeedData(ingredients: {}, recipes: [], prices: [])),
    ]);
    addTearDown(container.dispose);
    final router = await pumpGate(tester, container: container);

    await tester.tap(find.text(S.consentAccept));
    await tester.pumpAndSettle();
    expect(find.text(S.navToday), findsWidgets);
    expect(find.text(SR1.addRecipe), findsNothing);
    expect(find.text(SR1.collection), findsNothing);
    expect(router.canPop(), isFalse);
  });
}
