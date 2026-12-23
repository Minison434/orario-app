import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/l10n/s_s5.dart';
import 'package:my_app/core/platform/timer_alerts.dart';
import 'package:my_app/core/router/app_router.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/recipes/data/cooking_timers_store.dart';
import 'package:my_app/features/recipes/domain/step_timers.dart';
import 'package:my_app/features/recipes/presentation/cooking/cooking_timers.dart';
import 'package:my_app/features/recipes/presentation/cooking/running_timers_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 10, 22, 12);

class _Alerts implements TimerAlerts {
  final scheduled = <int>[];
  final cancelled = <int>[];

  @override
  Future<TimerAlertResult> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    scheduled.add(id);
    return TimerAlertResult.exact;
  }

  @override
  Future<void> cancel(int id) async => cancelled.add(id);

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

final _router = GoRouter(routes: [
  GoRoute(path: '/', builder: (context, state) => const Scaffold(body: Text('home'))),
  GoRoute(
    path: '/cook/:id',
    builder: (context, state) => Scaffold(body: Text('cook ${state.pathParameters['id']}')),
  ),
]);

RestoredTimers _restored(List<CookingTimer> timers) => RestoredTimers(
      timers: {'pancakes': timers},
      titles: const {'pancakes': 'Млинці'},
      boot: 7,
    );

Future<ProviderContainer> _pump(WidgetTester tester, RestoredTimers restored, _Alerts alerts) async {
  final container = ProviderContainer(overrides: [
    restoredCookingTimersProvider.overrideWithValue(restored),
    timerAlertsProvider.overrideWithValue(alerts),
    clockProvider.overrideWithValue(() => _now),
    routerProvider.overrideWithValue(_router),
  ]);
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(
      routerConfig: _router,
      builder: (context, child) => RunningTimersNotice(child: child ?? const SizedBox.shrink()),
    ),
  ));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('nothing is shown and nothing is asked when no timers were restored', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final alerts = _Alerts();
    await _pump(tester, const RestoredTimers(), alerts);

    expect(find.byType(MaterialBanner), findsNothing);
    expect(alerts.scheduled, isEmpty);
  });

  testWidgets('a banner shows the restored running timer, and Stop cancels its alarm', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final alerts = _Alerts();
    final endsAt = DateTime(2026, 10, 22, 12, 5);
    final timer = CookingTimer(
      id: 11,
      timer: const StepTimer(300),
      step: 1,
      endsAt: endsAt,
      alert: TimerAlertResult.exact,
    );
    final container = await _pump(tester, _restored([timer]), alerts);

    final text = SS5.timerRunning('Млинці', '12:05');
    expect(find.text(text), findsOneWidget);
    // The alarm is asked again after a force stop.
    expect(alerts.scheduled, [11]);

    await tester.tap(find.text(SS5.stopTimers));
    await tester.pumpAndSettle();
    expect(alerts.cancelled, contains(11));
    expect(find.text(text), findsNothing);
    expect(container.read(cookingTimersProvider)['pancakes'], isEmpty);
  });

  testWidgets('a paused timer is shown as paused', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final timer = CookingTimer(
      id: 12,
      timer: const StepTimer(300),
      step: 1,
      endsAt: _now,
      remaining: const Duration(minutes: 3),
    );
    final alerts = _Alerts();
    await _pump(tester, _restored([timer]), alerts);

    expect(find.text(SS5.timerPaused('Млинці')), findsOneWidget);
    expect(alerts.scheduled, isEmpty);
  });
}
