import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/platform/timer_alerts.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

import 'shot_kit.dart';

class _ExactAlerts implements TimerAlerts {
  @override
  Future<TimerAlertResult> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async => TimerAlertResult.exact;

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<bool> canScheduleExact() async => true;

  @override
  Future<void> openExactAlarmSettings() async {}

  @override
  Future<bool> notificationsAllowed() async => true;

  @override
  Future<bool> allowNotifications() async => true;

  @override
  Future<int?> bootCount() async => null;
}

final _start = DateTime(2026, 10, 14, 18);
DateTime _now = _start;

final _overrides = [
  clockProvider.overrideWithValue(() => _now),
  timerAlertsProvider.overrideWithValue(_ExactAlerts()),
];

Future<void> _tap(WidgetTester tester, String key, [int times = 1]) async {
  for (var i = 0; i < times; i++) {
    await tester.ensureVisible(find.byKey(ValueKey(key)));
    await tapShotKey(tester, key);
  }
}

/// Step 3 of borscht: several products and two times in the text.
Future<void> _toStep3(WidgetTester tester) async {
  _now = _start;
  await _tap(tester, 'cook_next', 2);
}

Future<void> _wait(WidgetTester tester, Duration passed) async {
  _now = _now.add(passed);
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  screenShot('s5_step', route: '/cook/borscht', overrides: _overrides, prepare: (tester, _) async {
    await _toStep3(tester);
  });

  screenShot('s5_ingredients', route: '/cook/borscht', overrides: _overrides, prepare: (tester, _) async {
    await _toStep3(tester);
    await _tap(tester, 'cook_ingredients');
  });

  screenShot('s5_timer', route: '/cook/borscht', overrides: _overrides, prepare: (tester, _) async {
    await _toStep3(tester);
    await _tap(tester, 'timer_300');
    await _wait(tester, const Duration(seconds: 75));
  });

  screenShot('s5_two_timers', route: '/cook/borscht', overrides: _overrides, prepare: (tester, _) async {
    await _toStep3(tester);
    await _tap(tester, 'timer_180');
    await _tap(tester, 'timer_300');
    await _wait(tester, const Duration(seconds: 40));
  });

  screenShot('s5_done', route: '/cook/borscht', overrides: _overrides, prepare: (tester, _) async {
    await _toStep3(tester);
    await _tap(tester, 'timer_180');
    await _wait(tester, const Duration(seconds: 200));
    // The finish buzz is three platform calls with 350 ms pauses: let each one answer.
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
      await tester.pump(const Duration(milliseconds: 400));
    }
  });

  screenShot('s5_finish', route: '/cook/borscht', overrides: _overrides, prepare: (tester, _) async {
    _now = _start;
    await _tap(tester, 'cook_next', 6);
  });

  screenShot('s5_nosteps', route: '/cook/nosteps', overrides: [
    ..._overrides,
    seedDataProvider.overrideWith((ref) async => const SeedData(
          ingredients: {},
          recipes: [
            Recipe(id: 'nosteps', title: 'Бутерброд', servings: 1, minutes: 5, ingredients: [], steps: []),
          ],
          prices: [],
        )),
  ]);

  screenShot('s5_scale13', route: '/cook/borscht', textScale: 1.3, overrides: _overrides,
      prepare: (tester, _) async {
    await _toStep3(tester);
    await _tap(tester, 'timer_300');
    await _wait(tester, const Duration(seconds: 75));
  });
}
