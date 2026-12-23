import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/nutrition/data/nutrition_providers.dart';
import 'package:my_app/features/onboarding/data/onboarding.dart';
import 'package:my_app/features/onboarding/presentation/welcome_screen.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/portion/data/portion_providers.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('1 person -> Далі x3 -> Скласти мій тиждень builds the first week for one', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final container = ProviderContainer(overrides: [
      initialOnboardingDoneProvider.overrideWithValue(false),
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(DateTime.utc(2026, 12, 21)),
    ]);
    addTearDown(container.dispose);

    // Seed data, plan and settings are real I/O: loaded outside the fake clock.
    await tester.runAsync(() async {
      await container.read(seedDataProvider.future);
      await container.read(mealPlanProvider.future);
      await container.read(familyProvider.future);
      await container.read(portionProfileProvider.future);
      await container.read(foodPreferencesProvider.future);
      await container.read(calorieGoalProvider.future);
      await container.read(budgetProvider.future);
    });

    // The default firstPlan (showAutoPlanSheet) is used on purpose.
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const WelcomeScreen()),
      GoRoute(path: '/today', builder: (_, _) => const Scaffold(body: Text('TODAY'))),
    ]);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();

    // Three people-to-meals steps with the default answers: one person, nothing else.
    for (var i = 0; i < 3; i++) {
      await tester.tap(find.byKey(const ValueKey('welcome_next')));
      await tester.pumpAndSettle();
    }
    expect(find.text(S.welcomeBudgetTitle), findsOneWidget);

    // Last step: saves the family, then the sheet with the real plan opens.
    await tester.tap(find.byKey(const ValueKey('welcome_next')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pumpAndSettle();
    expect(find.text(S.autoPlanTitle), findsOneWidget);

    // Accept the proposal: the entries are saved with real I/O.
    await tester.tap(find.byKey(const ValueKey('auto_plan_accept')));
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 500)));
    await tester.pumpAndSettle();
    expect(find.text('TODAY'), findsOneWidget);

    // One person: one adult who is "me", so every dish is planned for one portion.
    final members = container.read(familyProvider).value!;
    expect(members.length, 1);
    expect(members.single.type, MemberType.adult);
    expect(members.single.isSelf, isTrue);
    expect(container.read(defaultPortionsProvider), 1);
    expect(container.read(effectiveCalorieGoalProvider), 2000);

    final entries = container.read(mealPlanProvider).value!.entries;
    expect(entries, isNotEmpty);
    expect(entries.map((e) => e.portions).toSet(), {1});
  });
}
