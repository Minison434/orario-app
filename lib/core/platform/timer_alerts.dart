import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What happened to a request to ring a cooking timer.
enum TimerAlertResult { exact, inexact, noNotifications, cancelled, unavailable }

/// Rings when a cooking timer ends, even if the app is closed.
abstract class TimerAlerts {
  Future<TimerAlertResult> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  });

  Future<void> cancel(int id);

  Future<bool> canScheduleExact();

  Future<void> openExactAlarmSettings();

  /// Whether the person allows notifications for the app right now.
  Future<bool> notificationsAllowed();

  /// Asks for the notification permission (or opens its settings); true when allowed.
  Future<bool> allowNotifications();

  /// Number of device boots (Android boot id counter); null when unknown.
  Future<int?> bootCount();
}

/// Android: `MainActivity.kt` and `TimerReceiver.kt` on the channel `orario/timer`.
class ChannelTimerAlerts implements TimerAlerts {
  static const _channel = MethodChannel('orario/timer');

  // The latest schedule request of each timer that has not reached the alarm yet.
  final _pending = <int, Object>{};

  @override
  Future<TimerAlertResult> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async {
    final token = Object();
    _pending[id] = token;
    try {
      final allowed = await _channel.invokeMethod<bool>('requestNotificationPermission') ?? false;
      // Cancelled or rescheduled while the permission dialog was open.
      if (!identical(_pending[id], token)) return TimerAlertResult.cancelled;
      // Scheduled even without permission: the person may allow it before the timer ends.
      final kind = await _channel.invokeMethod<String>('schedule', {
        'id': id,
        'atMillis': at.millisecondsSinceEpoch,
        'title': title,
        'body': body,
      });
      if (!allowed) return TimerAlertResult.noNotifications;
      return kind == 'exact' ? TimerAlertResult.exact : TimerAlertResult.inexact;
    } on PlatformException {
      return TimerAlertResult.unavailable;
    } on MissingPluginException {
      return TimerAlertResult.unavailable;
    } finally {
      if (identical(_pending[id], token)) _pending.remove(id);
    }
  }

  @override
  Future<void> cancel(int id) async {
    _pending.remove(id);
    try {
      await _channel.invokeMethod<void>('cancel', {'id': id});
    } on PlatformException {
      // Nothing to do: the screen timer is stopped anyway.
    } on MissingPluginException {
      // No native part (a test or another platform).
    }
  }

  @override
  Future<bool> canScheduleExact() async {
    try {
      return await _channel.invokeMethod<bool>('canScheduleExact') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<void> openExactAlarmSettings() async {
    try {
      await _channel.invokeMethod<void>('openExactAlarmSettings');
    } on PlatformException {
      // The settings screen did not open; timers stay inexact.
    } on MissingPluginException {
      // No native part (a test or another platform).
    }
  }

  @override
  Future<bool> notificationsAllowed() async {
    try {
      return await _channel.invokeMethod<bool>('notificationsAllowed') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<bool> allowNotifications() async {
    try {
      return await _channel.invokeMethod<bool>('allowNotifications') ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  @override
  Future<int?> bootCount() async {
    try {
      return await _channel.invokeMethod<int>('bootCount');
    } on PlatformException {
      return null;
    } on MissingPluginException {
      return null;
    }
  }
}

class NoTimerAlerts implements TimerAlerts {
  @override
  Future<TimerAlertResult> schedule({
    required int id,
    required DateTime at,
    required String title,
    required String body,
  }) async => TimerAlertResult.unavailable;

  @override
  Future<void> cancel(int id) async {}

  @override
  Future<bool> canScheduleExact() async => false;

  @override
  Future<void> openExactAlarmSettings() async {}

  @override
  Future<bool> notificationsAllowed() async => false;

  @override
  Future<bool> allowNotifications() async => false;

  @override
  Future<int?> bootCount() async => null;
}

final timerAlertsProvider = Provider<TimerAlerts>(
  (ref) => Platform.isAndroid ? ChannelTimerAlerts() : NoTimerAlerts(),
);
