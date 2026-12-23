import '../../../core/platform/timer_alerts.dart';
import 'step_timers.dart';

/// A timer the person started in cooking mode.
class CookingTimer {
  const CookingTimer({
    required this.id,
    required this.timer,
    required this.step,
    required this.endsAt,
    this.remaining,
    this.alert,
    this.noticed = false,
  });

  /// Also the id of the alarm; fits in 31 bits.
  final int id;
  final StepTimer timer;

  /// Index of the recipe step the timer was started from.
  final int step;
  final DateTime endsAt;

  /// Time left while paused; null while running.
  final Duration? remaining;

  /// What the alarm request answered; null while it is being asked.
  final TimerAlertResult? alert;

  /// The screen has already buzzed for the end of this timer.
  final bool noticed;

  bool get isPaused => remaining != null;

  Duration left(DateTime now) {
    final d = remaining ?? endsAt.difference(now);
    return d.isNegative ? Duration.zero : d;
  }

  bool isFinished(DateTime now) => !isPaused && !now.isBefore(endsAt);

  CookingTimer copy({
    DateTime? endsAt,
    Duration? remaining,
    bool running = false,
    TimerAlertResult? alert,
    bool? noticed,
  }) =>
      CookingTimer(
        id: id,
        timer: timer,
        step: step,
        endsAt: endsAt ?? this.endsAt,
        remaining: running ? null : remaining ?? this.remaining,
        alert: alert ?? this.alert,
        noticed: noticed ?? this.noticed,
      );
}
