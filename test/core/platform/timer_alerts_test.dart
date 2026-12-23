import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/platform/timer_alerts.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const channel = MethodChannel('orario/timer');
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  final at = DateTime(2026, 1, 2, 3, 4, 5);
  late List<MethodCall> calls;
  late Future<Object?> Function(MethodCall call) answer;

  setUp(() {
    calls = [];
    answer = (call) async => switch (call.method) {
      'requestNotificationPermission' => true,
      'schedule' => 'exact',
      'canScheduleExact' => true,
      _ => null,
    };
    messenger.setMockMethodCallHandler(channel, (call) {
      calls.add(call);
      return answer(call);
    });
  });

  tearDown(() => messenger.setMockMethodCallHandler(channel, null));

  Future<TimerAlertResult> schedule(TimerAlerts alerts, {int id = 7, String title = 'Title'}) =>
      alerts.schedule(id: id, at: at, title: title, body: 'Body');

  List<String> methods() => [for (final call in calls) call.method];

  test('asks for permission, then schedules with all arguments', () async {
    expect(await schedule(ChannelTimerAlerts()), TimerAlertResult.exact);
    expect(methods(), ['requestNotificationPermission', 'schedule']);
    expect(calls.last.arguments, {
      'id': 7,
      'atMillis': at.millisecondsSinceEpoch,
      'title': 'Title',
      'body': 'Body',
    });
  });

  test('reports an inexact alarm', () async {
    answer = (call) async => call.method == 'schedule' ? 'inexact' : true;
    expect(await schedule(ChannelTimerAlerts()), TimerAlertResult.inexact);
  });

  test('schedules even when notifications are refused', () async {
    answer = (call) async => call.method == 'schedule' ? 'exact' : false;
    expect(await schedule(ChannelTimerAlerts()), TimerAlertResult.noNotifications);
    expect(methods(), ['requestNotificationPermission', 'schedule']);
  });

  test('cancel during the permission request stops the scheduling', () async {
    final permission = Completer<bool>();
    answer = (call) async => call.method == 'requestNotificationPermission' ? permission.future : null;
    final alerts = ChannelTimerAlerts();
    final result = schedule(alerts);
    await alerts.cancel(7);
    permission.complete(true);
    expect(await result, TimerAlertResult.cancelled);
    expect(methods(), isNot(contains('schedule')));
    expect(calls.singleWhere((c) => c.method == 'cancel').arguments, {'id': 7});
  });

  test('a new schedule of the same id replaces the waiting one', () async {
    final permission = Completer<bool>();
    answer = (call) async =>
        call.method == 'requestNotificationPermission' ? permission.future : 'exact';
    final alerts = ChannelTimerAlerts();
    final first = schedule(alerts, title: 'First');
    final second = schedule(alerts, title: 'Second');
    final other = schedule(alerts, id: 8, title: 'Other');
    permission.complete(true);
    expect(await first, TimerAlertResult.cancelled);
    expect(await second, TimerAlertResult.exact);
    expect(await other, TimerAlertResult.exact);
    final titles = [
      for (final call in calls)
        if (call.method == 'schedule') (call.arguments as Map)['title'],
    ];
    expect(titles, ['Second', 'Other']);
  });

  test('canScheduleExact and openExactAlarmSettings call the channel', () async {
    final alerts = ChannelTimerAlerts();
    expect(await alerts.canScheduleExact(), isTrue);
    await alerts.openExactAlarmSettings();
    expect(methods(), ['canScheduleExact', 'openExactAlarmSettings']);
  });

  test('platform errors do not escape', () async {
    answer = (call) async => throw PlatformException(code: 'broken');
    final alerts = ChannelTimerAlerts();
    expect(await schedule(alerts), TimerAlertResult.unavailable);
    await alerts.cancel(7);
    expect(await alerts.canScheduleExact(), isFalse);
    await alerts.openExactAlarmSettings();
  });

  test('a missing plugin does not escape', () async {
    messenger.setMockMethodCallHandler(channel, null);
    final alerts = ChannelTimerAlerts();
    expect(await schedule(alerts), TimerAlertResult.unavailable);
    await alerts.cancel(7);
    expect(await alerts.canScheduleExact(), isFalse);
    await alerts.openExactAlarmSettings();
  });

  test('the stub is unavailable', () async {
    final alerts = NoTimerAlerts();
    expect(await schedule(alerts), TimerAlertResult.unavailable);
    expect(await alerts.canScheduleExact(), isFalse);
    expect(calls, isEmpty);
  });
}
