// Core set of design-review pictures: every main screen, its empty and large
// (text scale 1.5) variants, the sign-in forms, the family group and the welcome flow.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/family_group/data/group_providers.dart';
import 'package:my_app/features/family_group/data/in_memory_group_repository.dart';
import 'package:my_app/features/family_group/domain/family_group.dart';
import 'package:my_app/features/onboarding/data/onboarding.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';

import 'shot_data.dart';
import 'shot_kit.dart';

Future<void> Function(WidgetTester, ProviderContainer) _period(PlanPeriod period) {
  return (tester, container) async {
    container.read(plannerViewProvider.notifier).setPeriod(period);
    await settleShot(tester);
  };
}

/// Marks the first [count] purchases as bought, in the order the list shows them.
/// The mark goes through the app's own notifier (the same call a tap makes, and the
/// same store): a tap on a checkbox below the bottom edge hit the bottom bar instead.
Future<void> Function(WidgetTester, ProviderContainer) _checkboxes(int count) {
  return (tester, container) async {
    final range = container.read(plannerViewProvider).range;
    final list = container.read(shoppingListProvider)!;
    final items = [for (final aisle in list.byAisle.values) ...aisle];
    for (final item in items.take(count)) {
      final key = itemKey(range, item);
      await tester.runAsync(() => container.read(checkedItemsProvider.notifier).toggle(key));
      await settleShot(tester);
    }
  };
}

/// In-memory group: the owner plus two invited people (adult and child).
/// Filled once per run, before the first group picture is shown.
final InMemoryGroupRepository _group = InMemoryGroupRepository();
bool _groupReady = false;

Future<void> _prepareGroup() async {
  if (_groupReady) return;
  _groupReady = true;
  await _group.createGroup('me');
  final adult = await _group.invite('me', GroupRole.member);
  await _group.acceptInvitation('u2', adult.id);
  await _group.setMyName('u2', 'Андрій');
  final child = await _group.invite('me', GroupRole.child);
  await _group.acceptInvitation('u3', child.id);
  await _group.setMyName('u3', 'Соломія');
}

final List<Override> _groupOverrides = [
  authUserProvider.overrideWith((ref) => Stream.value(shotGroupOwner)),
  familyGroupRepositoryProvider.overrideWithValue(_group),
];

void main() {
  // Planner: day, week, month; each with empty and large variants.
  final plans = <(String, PlanPeriod?)>[
    ('today', null),
    ('plan_day', PlanPeriod.day),
    ('plan_week', PlanPeriod.week),
    ('plan_month', PlanPeriod.month),
  ];
  for (final (name, period) in plans) {
    final route = name == 'today' ? '/today' : '/planner';
    final prepare = period == null ? null : _period(period);
    screenShot(name, route: route, prepare: prepare);
    screenShot('${name}_empty', route: route, empty: true, prepare: prepare);
    screenShot('${name}_large', route: route, textScale: 1.5, prepare: prepare);
  }

  // No plan of the week in the prefs: the week has free slots for the generator.
  screenShot('auto_plan', route: '/planner', withoutPlan: true,
      prepare: (tester, container) async {
    container.read(plannerViewProvider.notifier).setPeriod(PlanPeriod.week);
    await settleShot(tester);
    await tester.tap(find.text(S.autoPlanTitle));
    await settleShot(tester);
  });

  screenShot('recipes', route: '/recipes');
  screenShot('recipes_empty', route: '/recipes', empty: true,
      prepare: (tester, _) async {
    await tester.enterText(find.byType(TextField).first, 'zzqxw');
    await settleShot(tester);
  });
  screenShot('recipes_large', route: '/recipes', textScale: 1.5);

  screenShot('recipe_detail', route: '/recipes/borscht');
  screenShot('recipe_detail_steps', route: '/recipes/borscht',
      prepare: (tester, _) async {
    await tester.scrollUntilVisible(
      find.text(S.steps),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    await settleShot(tester);
  });
  screenShot('cooking', route: '/cook/borscht?p=3');
  screenShot('own_recipe', route: '/own-recipe/new');

  screenShot('shopping', route: '/shopping', prepare: _checkboxes(3));
  screenShot('shopping_empty', route: '/shopping', empty: true);
  screenShot('shopping_large', route: '/shopping', textScale: 1.5, prepare: _checkboxes(3));

  screenShot('budget', route: '/budget');
  screenShot('profile', route: '/profile');
  screenShot('food', route: '/food');
  screenShot('family', route: '/family');
  screenShot('portion', route: '/portion');

  final shotAuth = [authRepositoryProvider.overrideWithValue(const ShotAuth())];
  screenShot('sign_in', route: '/auth/sign-in', empty: true, overrides: shotAuth);
  screenShot('sign_up', route: '/auth/sign-up', empty: true, overrides: shotAuth);

  screenShot('group', route: '/group', empty: true,
      overrides: _groupOverrides,
      prepare: (tester, container) async {
    await tester.runAsync(_prepareGroup);
    container.invalidate(myGroupProvider);
    await settleShot(tester);
  });

  // Welcome flow: one picture per step, the same run as the real first start.
  final onboarding = [
    onboardingRequiredProvider.overrideWithValue(true),
    initialOnboardingDoneProvider.overrideWithValue(false),
  ];
  for (var step = 1; step <= 4; step++) {
    screenShot('welcome_$step', route: '/welcome', empty: true, overrides: onboarding,
        prepare: (tester, _) async {
      for (var i = 1; i < step; i++) {
        await tapShotKey(tester, 'welcome_next');
      }
    });
  }
}
