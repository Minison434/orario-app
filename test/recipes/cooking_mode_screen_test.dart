import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/l10n/s_s5.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/platform/screen_awake.dart';
import 'package:my_app/core/platform/timer_alerts.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/ratings/presentation/star_rating.dart';
import 'package:my_app/features/recipes/presentation/cooking_mode_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeAwake implements ScreenAwake {
  final calls = <bool>[];

  @override
  Future<void> set(bool on) async => calls.add(on);
}

class _FakeAlerts implements TimerAlerts {
  TimerAlertResult result = TimerAlertResult.exact;
  bool exactAllowed = false;
  int settingsOpened = 0;
  final scheduled = <({int id, DateTime at, String title, String body})>[];
  final cancelled = <int>[];

  @override
  Future<TimerAlertResult> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    scheduled.add((id: id, at: at, title: title, body: body));
    return result;
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

  @override
  Future<bool> canScheduleExact() async => exactAllowed;

  @override
  Future<void> openExactAlarmSettings() async => settingsOpened++;

  bool notifAllowed = false;
  bool allowResult = false;
  int allowAsked = 0;
  int? boot;

  @override
  Future<bool> notificationsAllowed() async => notifAllowed;

  @override
  Future<bool> allowNotifications() async {
    allowAsked++;
    return allowResult;
  }

  @override
  Future<int?> bootCount() async => boot;
}

const _flour = Ingredient(id: 'flour', name: 'Борошно', aisle: Aisle.grocery);

const _salt = Ingredient(id: 'salt', name: 'Сіль', aisle: Aisle.grocery);

Recipe _pancakes({List<String>? steps}) => Recipe(
      id: 'pancakes',
      title: 'Млинці',
      servings: 4,
      minutes: 30,
      ingredients: [
        RecipeIngredient(ingredientId: 'salt', quantity: Quantity.of(5, Unit.g)),
        RecipeIngredient(ingredientId: 'flour', quantity: Quantity.of(200, Unit.g)),
      ],
      steps: steps ??
          const [
            'Змішайте борошно з молоком.',
            'Випікайте млинці по 2 хвилини з кожного боку.',
            'Накрийте й залиште на 10 хвилин.',
          ],
    );

class _Env {
  final awake = _FakeAwake();
  final alerts = _FakeAlerts();
  DateTime now = DateTime(2026, 10, 22, 12);

  /// A home page with a button that opens cooking mode, so that it can be left.
  Future<void> open(WidgetTester tester, {List<String>? steps}) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(
      overrides: [
        seedDataProvider.overrideWith((ref) async => SeedData(
              ingredients: const {'flour': _flour, 'salt': _salt},
              recipes: [_pancakes(steps: steps)],
              prices: const [],
            )),
        screenAwakeProvider.overrideWithValue(awake),
        timerAlertsProvider.overrideWithValue(alerts),
        clockProvider.overrideWithValue(() => now),
      ],
      child: MaterialApp(
        home: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const CookingModeScreen(recipeId: 'pancakes')),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ));
    await reopen(tester);
  }

  Future<void> reopen(WidgetTester tester) async {
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  /// Comes back from the background: no tick in between.
  Future<void> resumeAfter(WidgetTester tester, Duration passed) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = now.add(passed);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
  }
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) => _tap(tester, find.byKey(ValueKey(key)));

/// Opens step 2 and starts its two minute timer.
Future<void> _startTimer(WidgetTester tester) async {
  await _tapKey(tester, 'cook_next');
  await _tapKey(tester, 'timer_120');
}

void main() {
  testWidgets('cooking mode: steps, timer from the text, ingredients, screen kept on', (tester) async {
    final env = _Env();
    await env.open(tester);

    // The screen is kept on; step 1 of 3, no timer chip (no time in the text).
    expect(env.awake.calls, [true]);
    expect(find.text(SS5.step(1, 3)), findsOneWidget);
    expect(find.text('Змішайте борошно з молоком.'), findsOneWidget);
    expect(find.byType(ActionChip), findsNothing);
    final prev = tester.widget<FilledButton>(find.byKey(const ValueKey('cook_prev')));
    expect(prev.onPressed, isNull);

    // Step 2 has "2 хвилини": a timer chip appears and counts down.
    await _tapKey(tester, 'cook_next');
    expect(find.text(SS5.step(2, 3)), findsOneWidget);
    expect(find.byKey(const ValueKey('timer_120')), findsOneWidget);
    await _tapKey(tester, 'timer_120');
    expect(find.text('02:00'), findsOneWidget);
    expect(find.byKey(const ValueKey('timer_120')), findsNothing); // already started

    env.now = env.now.add(const Duration(seconds: 65));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('00:55'), findsOneWidget);

    // The timer keeps running when the person goes to the next step.
    await _tapKey(tester, 'cook_next');
    expect(find.text(SS5.step(3, 3)), findsOneWidget);
    expect(find.text('00:55'), findsOneWidget);

    // Time is up: the card says so and can be dismissed.
    env.now = env.now.add(const Duration(seconds: 60));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text(S.cookTimerDone('2 хв')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2)); // the buzz finishes
    await _tapKey(tester, 'timer_stop');
    expect(find.text(S.cookTimerDone('2 хв')), findsNothing);
    expect(env.alerts.cancelled, [env.alerts.scheduled.single.id]);

    // Ingredients are one tap away, counted for the recipe's portions.
    await _tapKey(tester, 'cook_ingredients');
    expect(find.text('Борошно'), findsOneWidget);
    expect(find.textContaining('200'), findsOneWidget);
    await tester.tapAt(const Offset(10, 10)); // close the sheet
    await tester.pumpAndSettle();

    // The last step offers "Готово"; leaving the screen lets the screen sleep again.
    expect(find.text(S.cookFinish), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    expect(env.awake.calls, [true, false]);
  });

  testWidgets('time passed in the background is counted without ticks', (tester) async {
    final env = _Env();
    await env.open(tester);
    await _startTimer(tester);

    await env.resumeAfter(tester, const Duration(seconds: 65));
    expect(find.text('00:55'), findsOneWidget);

    await env.resumeAfter(tester, const Duration(seconds: 100));
    expect(find.text(S.cookTimerDone('2 хв')), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });

  testWidgets('alarm: schedule, pause, resume, reset', (tester) async {
    final env = _Env();
    await env.open(tester);
    final start = env.now;
    await _startTimer(tester);

    final first = env.alerts.scheduled.single;
    expect(first.at, start.add(const Duration(seconds: 120)));
    expect(first.title, 'Млинці');
    expect(first.body, SS5.timerBody('2 хв'));

    env.now = env.now.add(const Duration(seconds: 30));
    await _tap(tester, find.byTooltip(SS5.pause));
    expect(env.alerts.cancelled, [first.id]);

    env.now = env.now.add(const Duration(minutes: 5));
    await _tap(tester, find.byTooltip(SS5.resume));
    expect(env.alerts.scheduled.last.id, first.id);
    expect(env.alerts.scheduled.last.at, env.now.add(const Duration(seconds: 90)));
    expect(find.text('01:30'), findsOneWidget);

    await _tapKey(tester, 'timer_stop');
    expect(env.alerts.cancelled, [first.id, first.id]);
    expect(find.text('01:30'), findsNothing);
  });

  testWidgets('inexact alarms: a line that opens the settings', (tester) async {
    final env = _Env()..alerts.result = TimerAlertResult.inexact;
    await env.open(tester);
    await _startTimer(tester);

    expect(find.text(SS5.inexact), findsOneWidget);
    await _tap(tester, find.text(SS5.enable));
    expect(env.alerts.settingsOpened, 1);

    env.alerts
      ..exactAllowed = true
      ..result = TimerAlertResult.exact;
    await env.resumeAfter(tester, const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text(SS5.inexact), findsNothing);
    expect(env.alerts.scheduled, hasLength(2));
  });

  testWidgets('no notifications: the line stays while the permission is missing', (tester) async {
    final env = _Env()..alerts.result = TimerAlertResult.noNotifications;
    await env.open(tester);
    await _startTimer(tester);

    expect(find.text(SS5.noNotifications), findsOneWidget);
    env.alerts.allowResult = false;
    await _tap(tester, find.text(SS5.allow));
    expect(env.alerts.allowAsked, 1);
    expect(env.alerts.scheduled, hasLength(1));
    expect(find.text(SS5.noNotifications), findsOneWidget);
  });

  testWidgets('no notifications: a given permission hides the line and reschedules', (tester) async {
    final env = _Env()..alerts.result = TimerAlertResult.noNotifications;
    await env.open(tester);
    await _startTimer(tester);

    expect(find.text(SS5.noNotifications), findsOneWidget);
    env.alerts
      ..allowResult = true
      ..result = TimerAlertResult.exact;
    await _tap(tester, find.text(SS5.allow));
    expect(env.alerts.allowAsked, 1);
    expect(env.alerts.scheduled, hasLength(2));
    expect(find.text(SS5.noNotifications), findsNothing);
  });

  testWidgets('no notifications: resume with the permission given hides the line', (tester) async {
    final env = _Env()..alerts.result = TimerAlertResult.noNotifications;
    await env.open(tester);
    await _startTimer(tester);

    expect(find.text(SS5.noNotifications), findsOneWidget);
    env.alerts
      ..notifAllowed = true
      ..result = TimerAlertResult.exact;
    await env.resumeAfter(tester, const Duration(seconds: 1));
    await tester.pumpAndSettle();
    expect(find.text(SS5.noNotifications), findsNothing);
    expect(env.alerts.scheduled, hasLength(2));
  });

  testWidgets('no picture of the alarms: the line says to keep the screen on', (tester) async {
    final env = _Env()..alerts.result = TimerAlertResult.unavailable;
    await env.open(tester);
    await _startTimer(tester);

    expect(find.text(SS5.keepScreenOn), findsOneWidget);
    expect(find.text(SS5.allow), findsNothing);
  });

  testWidgets('leaving with a running timer asks first', (tester) async {
    final env = _Env();
    await env.open(tester);
    await _startTimer(tester);

    // Closing the sheet asks nothing.
    await _tapKey(tester, 'cook_ingredients');
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.text(SS5.leaveTitle), findsNothing);

    await _tap(tester, find.byTooltip(SS5.close));
    expect(find.text(SS5.leaveTitle), findsOneWidget);
    expect(find.text(SS5.leaveWillRing), findsOneWidget);
    await _tap(tester, find.text(SS5.stay));
    expect(find.byType(CookingModeScreen), findsOneWidget);

    await tester.binding.handlePopRoute(); // system back
    await tester.pumpAndSettle();
    await _tap(tester, find.text(SS5.leave));
    expect(find.byType(CookingModeScreen), findsNothing);
    expect(env.alerts.cancelled, isEmpty);

    await env.reopen(tester);
    expect(find.text('02:00'), findsOneWidget);

    await _tap(tester, find.byTooltip(SS5.close));
    await _tap(tester, find.text(SS5.stopAndLeave));
    expect(find.byType(CookingModeScreen), findsNothing);
    expect(env.alerts.cancelled, [env.alerts.scheduled.single.id]);

    await env.reopen(tester);
    expect(find.text('02:00'), findsNothing);
  });

  testWidgets('leaving with a paused timer says it is kept', (tester) async {
    final env = _Env();
    await env.open(tester);
    await _startTimer(tester);
    await _tap(tester, find.byTooltip(SS5.pause));

    await _tap(tester, find.byTooltip(SS5.close));
    expect(find.text(SS5.leavePaused), findsOneWidget);
    await _tap(tester, find.text(SS5.leave));
    expect(find.byType(CookingModeScreen), findsNothing);
  });

  testWidgets('products line, swipe and the finish view with a rating', (tester) async {
    final env = _Env();
    await env.open(tester);

    final line = find.byKey(const ValueKey('cook_step_products'));
    expect(line, findsOneWidget);
    expect(find.textContaining('Борошно '), findsOneWidget);
    expect(find.textContaining('200'), findsOneWidget);
    expect(find.textContaining('Сіль'), findsNothing);
    expect(tester.getSize(line).height, greaterThanOrEqualTo(48));

    // The line opens the sheet: the products of this step first, then the rest.
    await _tapKey(tester, 'cook_step_products');
    expect(find.text('Борошно'), findsOneWidget);
    expect(find.text('Сіль'), findsOneWidget);
    expect(find.textContaining('200'), findsNWidgets(2)); // the line and the sheet
    double top(String text) => tester.getTopLeft(find.text(text)).dy;
    expect(top(SS5.forStep), lessThan(top('Борошно')));
    expect(top('Борошно'), lessThan(top(SS5.rest)));
    expect(top(SS5.rest), lessThan(top('Сіль')));
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    await tester.fling(find.byType(PageView), const Offset(-500, 0), 1000);
    await tester.pumpAndSettle();
    expect(find.text(SS5.step(2, 3)), findsOneWidget);
    expect(line, findsNothing);

    await _tapKey(tester, 'cook_next');
    await _tapKey(tester, 'cook_next');
    expect(find.text(SS5.enjoy), findsOneWidget);
    expect(find.text('Млинці'), findsNothing);

    // The finish screen has no stars: the rating lives on the recipe page.
    expect(find.byType(StarRating), findsNothing);
    expect(find.byTooltip(S.rateTooltip(4)), findsNothing);

    await _tap(tester, find.widgetWithText(FilledButton, SS5.close));
    expect(find.byType(CookingModeScreen), findsNothing);
  });

  testWidgets('with nothing under the screen, close goes to today', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final router = GoRouter(
      initialLocation: '/cook',
      routes: [
        GoRoute(path: '/cook', builder: (_, _) => const CookingModeScreen(recipeId: 'pancakes')),
        GoRoute(path: '/today', builder: (_, _) => const Scaffold(body: Text('today'))),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        seedDataProvider.overrideWith((ref) async => SeedData(
              ingredients: const {'flour': _flour, 'salt': _salt},
              recipes: [_pancakes()],
              prices: const [],
            )),
        screenAwakeProvider.overrideWithValue(_FakeAwake()),
        timerAlertsProvider.overrideWithValue(_FakeAlerts()),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pumpAndSettle();
    await _tap(tester, find.byTooltip(SS5.close));
    expect(find.text('today'), findsOneWidget);
    expect(find.byType(CookingModeScreen), findsNothing);
  });

  testWidgets('a recipe without steps', (tester) async {
    final env = _Env();
    await env.open(tester, steps: const []);
    expect(find.text(SS5.noSteps), findsOneWidget);
    await _tap(tester, find.byTooltip(SS5.close));
    expect(find.byType(CookingModeScreen), findsNothing);
  });

  testWidgets('loading shows a skeleton', (tester) async {
    final never = Completer<SeedData>();
    await tester.pumpWidget(ProviderScope(
      overrides: [
        seedDataProvider.overrideWith((ref) => never.future),
        screenAwakeProvider.overrideWithValue(_FakeAwake()),
      ],
      child: const MaterialApp(home: CookingModeScreen(recipeId: 'pancakes')),
    ));
    await tester.pump();
    expect(find.byType(SkeletonList), findsOneWidget);
    expect(find.byTooltip(SS5.close), findsOneWidget);
  });

  testWidgets('a load error offers a retry', (tester) async {
    var loads = 0;
    await tester.pumpWidget(ProviderScope(
      retry: (_, _) => null,
      overrides: [
        seedDataProvider.overrideWith((ref) async {
          loads++;
          throw Exception('broken');
        }),
        screenAwakeProvider.overrideWithValue(_FakeAwake()),
      ],
      child: const MaterialApp(home: CookingModeScreen(recipeId: 'pancakes')),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorState), findsOneWidget);
    expect(find.byTooltip(SS5.close), findsOneWidget);

    await tester.tap(find.byType(FilledButton));
    await tester.pumpAndSettle();
    expect(loads, 2);
  });

  testWidgets('no overflow on a small screen with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final env = _Env()..alerts.result = TimerAlertResult.noNotifications;
    await env.open(tester);
    await _startTimer(tester);
    await env.resumeAfter(tester, const Duration(seconds: 200));
    await tester.pump(const Duration(seconds: 2)); // the buzz finishes
    await _tapKey(tester, 'cook_next');
    await _tapKey(tester, 'timer_600');
    expect(find.text(S.cookTimerDone('2 хв')), findsOneWidget);
    expect(tester.takeException(), isNull);

    await _tapKey(tester, 'cook_next');
    expect(find.text(SS5.enjoy), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
