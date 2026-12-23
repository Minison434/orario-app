import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/l10n/s_s8.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/storage/safe_prefs.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/onboarding/data/onboarding.dart';
import 'package:my_app/features/onboarding/presentation/welcome_screen.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FailingPreferences extends FoodPreferencesNotifier {
  @override
  Future<void> save(FoodPreferences value) async => throw const StorageWriteException('food_prefs_v1');
}

/// The second add fails once; every other call is saved as usual.
class _FailingFamily extends FamilyNotifier {
  int _adds = 0;

  @override
  Future<void> add(FamilyMember member) async {
    _adds++;
    if (_adds == 2) throw const StorageWriteException('family_v1');
    return super.add(member);
  }
}

void main() {
  late ProviderContainer container;
  late int planCalls;

  Future<void> open(
    WidgetTester tester, {
    bool failingSave = false,
    bool failingFamily = false,
    Map<String, Object> prefs = const {},
  }) async {
    SharedPreferences.setMockInitialValues(prefs);
    planCalls = 0;
    container = ProviderContainer(overrides: [
      initialOnboardingDoneProvider.overrideWithValue(false),
      if (failingSave) foodPreferencesProvider.overrideWith(_FailingPreferences.new),
      if (failingFamily) familyProvider.overrideWith(_FailingFamily.new),
    ]);
    addTearDown(container.dispose);
    final router = GoRouter(routes: [
      GoRoute(
        path: '/',
        builder: (_, _) => WelcomeScreen(firstPlan: (_) async => planCalls++),
      ),
      GoRoute(path: '/today', builder: (_, _) => const Scaffold(body: Text('TODAY'))),
    ]);
    tester.view.physicalSize = const Size(900, 1800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
  }

  Future<void> next(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('welcome_next')));
    await tester.pumpAndSettle();
  }

  testWidgets('four questions are saved and the first plan is offered', (tester) async {
    await open(tester);

    // 1. Who is at the table: three people, one of them a child.
    expect(find.text(S.welcomePeopleTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('children')), findsNothing);
    await tester.tap(find.byKey(const ValueKey('people_plus')));
    await tester.tap(find.byKey(const ValueKey('people_plus')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('children')));
    await tester.pumpAndSettle();
    await next(tester);

    // 2. Meals: two a day and a snack.
    expect(find.text(S.welcomeMealsTitle), findsOneWidget);
    await tester.tap(find.text(S.foodMealsTwo));
    await tester.tap(find.byKey(const ValueKey('welcome_snacks')));
    await tester.pumpAndSettle();
    await next(tester);

    // 3. Allergens: gluten.
    expect(find.text(S.welcomeAllergensTitle), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('welcome_allergen_gluten')));
    await tester.pumpAndSettle();
    await next(tester);

    // 4. A weekly budget; nonsense is refused, a number is accepted.
    expect(find.text(S.welcomeBudgetTitle), findsOneWidget);
    await tester.enterText(find.byKey(const ValueKey('welcome_budget')), '5000000');
    await next(tester);
    expect(find.text(S.welcomeBudgetInvalid), findsOneWidget);
    expect(container.read(onboardingDoneProvider), isFalse);
    await tester.enterText(find.byKey(const ValueKey('welcome_budget')), '1 500');
    await next(tester);

    // Everything is saved, the first plan was asked for, and the person lands on Today.
    final prefs = container.read(foodPreferencesValueProvider);
    expect(prefs.mainMeals, 2);
    expect(prefs.snacks, isTrue);
    expect(prefs.allergens, {Allergen.gluten});

    final members = container.read(familyProvider).value!;
    expect(members.length, 3);
    expect(members.first.isSelf, isTrue);
    expect(members.last.type, MemberType.child);
    expect(members.where((m) => m.type == MemberType.adult).length, 2);

    final budget = container.read(budgetProvider).value!;
    expect(budget.period, PlanPeriod.week);
    expect(budget.amount.kopecks, 150000);

    expect(container.read(onboardingDoneProvider), isTrue);
    expect(planCalls, 1);
    expect(find.text('TODAY'), findsOneWidget);
  });

  testWidgets('a suggestion chip fills the budget and shows the sum per day', (tester) async {
    await open(tester);
    for (var i = 0; i < 3; i++) {
      await next(tester);
    }
    expect(find.textContaining('на день'), findsNothing);

    await tester.tap(find.text('1\u00A0500'));
    await tester.pumpAndSettle();
    final field = tester.widget<TextField>(find.byKey(const ValueKey('welcome_budget')));
    expect(field.controller!.text, '1500');
    expect(find.text(SS8.perDay('≈ 214 грн')), findsOneWidget);

    await tester.enterText(find.byKey(const ValueKey('welcome_budget')), '0');
    await tester.pumpAndSettle();
    expect(find.textContaining('на день'), findsNothing);
  });

  testWidgets('a failed save keeps the step and the typed value', (tester) async {
    await open(tester, failingSave: true);
    for (var i = 0; i < 3; i++) {
      await next(tester);
    }
    await tester.enterText(find.byKey(const ValueKey('welcome_budget')), '1500');
    await next(tester);

    expect(find.text(SS8.saveFailed), findsOneWidget);
    expect(find.text(S.welcomeBudgetTitle), findsOneWidget);
    expect(find.text('1500'), findsOneWidget);
    expect(find.text('TODAY'), findsNothing);
    expect(planCalls, 0);
    expect(container.read(onboardingDoneProvider), isFalse);
    final button = tester.widget<FilledButton>(find.byKey(const ValueKey('welcome_next')));
    expect(button.onPressed, isNotNull);
  });

  testWidgets('a failed family save is finished on the next try without duplicates', (tester) async {
    await open(tester, failingFamily: true);
    await tester.tap(find.byKey(const ValueKey('people_plus')));
    await tester.tap(find.byKey(const ValueKey('people_plus')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('children')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await next(tester);
    }
    await tester.enterText(find.byKey(const ValueKey('welcome_budget')), '1 500');
    await next(tester);

    // The first member is saved, the second one fails: the step stays and nothing is offered.
    expect(find.text(SS8.saveFailed), findsOneWidget);
    expect(container.read(familyProvider).value!.length, 1);
    expect(planCalls, 0);

    // Between the tries the saved first member is renamed.
    final first = container.read(familyProvider).value!.first;
    await tester.runAsync(() => container.read(familyProvider.notifier).change(first.copyWith(name: 'Олена')));
    // Let the snackbar go, it covers the Next button.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    await next(tester);
    // The retry saves two more members with real storage I/O: let it finish before reading.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();

    final members = container.read(familyProvider).value!;
    expect(members.length, 3);
    expect(members.map((m) => m.id).toSet().length, 3);
    expect(members.first.id, first.id);
    expect(members.first.name, 'Олена');
    expect(members.first.isSelf, isTrue);
    expect(members.where((m) => m.type == MemberType.child).length, 1);
    expect(members.last.type, MemberType.child);
    expect(container.read(onboardingDoneProvider), isTrue);
    expect(planCalls, 1);
  });

  testWidgets('a family saved before the questions is not added to', (tester) async {
    final existing = FamilyMember.of('m1', MemberType.adult).copyWith(isSelf: true, name: 'Олена');
    await open(tester, prefs: {'family_v1': encodeFamily([existing])});
    await tester.tap(find.byKey(const ValueKey('people_plus')));
    await tester.tap(find.byKey(const ValueKey('people_plus')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await next(tester);
    }
    await tester.enterText(find.byKey(const ValueKey('welcome_budget')), '1 500');
    await next(tester);

    final members = container.read(familyProvider).value!;
    expect(members.length, 1);
    expect(members.single.id, 'm1');
    expect(members.single.name, 'Олена');
    expect(container.read(onboardingDoneProvider), isTrue);
  });

  testWidgets('Пропустити leaves the family empty and gives one portion', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('welcome_skip')));
    await tester.pumpAndSettle();

    final members = await tester.runAsync(() => container.read(familyProvider.future));
    expect(members, isEmpty);
    expect(container.read(defaultPortionsProvider), 1);
    expect(container.read(onboardingDoneProvider), isTrue);
    expect(planCalls, 0);
    expect(find.text('TODAY'), findsOneWidget);
  });

  testWidgets('two people with a child, back to one -> one adult', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('people_plus')));
    await tester.tap(find.byKey(const ValueKey('people_plus')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('children')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('people_minus')));
    await tester.tap(find.byKey(const ValueKey('people_minus')));
    await tester.pumpAndSettle();
    for (var i = 0; i < 3; i++) {
      await next(tester);
    }
    await next(tester);

    final members = container.read(familyProvider).value!;
    expect(members.length, 1);
    expect(members.single.type, MemberType.adult);
    expect(members.single.isSelf, isTrue);
    expect(planCalls, 1);
  });

  testWidgets('no overflow on a narrow screen with a large font', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await open(tester);
    tester.view.physicalSize = const Size(320, 640);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const ValueKey('people_plus')));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    for (var i = 0; i < 3; i++) {
      await next(tester);
      expect(tester.takeException(), isNull);
    }
  });
}
