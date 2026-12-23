import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/s_s5.dart';
import '../../../../core/platform/timer_alerts.dart';
import '../../../planner/data/planner_providers.dart';
import '../../data/cooking_timers_store.dart';
import '../../domain/cooking_timer.dart';
import '../../domain/step_timers.dart';

export '../../domain/cooking_timer.dart';

/// Timers per recipe id. Kept for the whole app session and saved on every change, so a timer
/// left running is still there after cooking mode is closed or the app is restarted. The alarms
/// are asked from the system; after a reboot the saved timers are dropped (see the store).
class CookingTimersNotifier extends Notifier<Map<String, List<CookingTimer>>> {
  int _counter = 0;

  // Title of each recipe with timers, shown in the notice of the running timers.
  Map<String, String> _titles = {};
  int? _boot;

  // Saves run one after another; a failed save must not stop the app.
  Future<void> _writes = Future<void>.value();

  @override
  Map<String, List<CookingTimer>> build() {
    final restored = ref.read(restoredCookingTimersProvider);
    _titles = {...restored.titles};
    _boot = restored.boot;
    return {
      for (final e in restored.timers.entries) e.key: List<CookingTimer>.of(e.value),
    };
  }

  DateTime _now() => ref.read(clockProvider)();

  List<CookingTimer> of(String recipeId) => state[recipeId] ?? const [];

  /// The recipe title remembered with the timers; empty when unknown.
  String titleOf(String recipeId) => _titles[recipeId] ?? '';

  CookingTimer? _find(String recipeId, int id) {
    for (final t in of(recipeId)) {
      if (t.id == id) return t;
    }
    return null;
  }

  void _put(String recipeId, List<CookingTimer> timers) {
    state = {...state, recipeId: timers};
    final snapshot = {...state};
    final titles = {..._titles};
    final boot = _boot;
    _writes = _writes
        .then((_) => saveCookingTimers(snapshot, titles, boot))
        .catchError((Object _) {});
  }

  void _replace(String recipeId, CookingTimer next) =>
      _put(recipeId, [for (final t in of(recipeId)) t.id == next.id ? next : t]);

  /// Returns what the alarm request answered.
  Future<TimerAlertResult> start(String recipeId, String title, StepTimer suggested, {required int step}) {
    final now = _now();
    final timer = CookingTimer(
      id: (now.millisecondsSinceEpoch + _counter++) % 0x7fffffff,
      timer: suggested,
      step: step,
      endsAt: now.add(Duration(seconds: suggested.seconds)),
    );
    _titles[recipeId] = title;
    _put(recipeId, [...of(recipeId), timer]);
    return _schedule(recipeId, title, timer);
  }

  Future<TimerAlertResult> _schedule(String recipeId, String title, CookingTimer timer) async {
    final alerts = ref.read(timerAlertsProvider);
    final result = await alerts.schedule(
      id: timer.id,
      at: timer.endsAt,
      title: title,
      body: SS5.timerBody(timer.timer.label),
    );
    if (!ref.mounted) return result;
    final current = _find(recipeId, timer.id);
    if (current == null || current.isPaused) {
      // Removed or paused while the request was waiting: no alarm must stay behind.
      await alerts.cancel(timer.id);
      return TimerAlertResult.cancelled;
    }
    // Rescheduled meanwhile: the newer request owns the timer.
    if (current.endsAt != timer.endsAt || result == TimerAlertResult.cancelled) {
      return TimerAlertResult.cancelled;
    }
    _replace(recipeId, current.copy(running: true, alert: result));
    return result;
  }

  Future<void> pause(String recipeId, int id) async {
    final timer = _find(recipeId, id);
    final now = _now();
    if (timer == null || timer.isPaused || timer.isFinished(now)) return;
    _replace(recipeId, timer.copy(remaining: timer.left(now)));
    await ref.read(timerAlertsProvider).cancel(id);
  }

  Future<TimerAlertResult?> resume(String recipeId, String title, int id) async {
    final timer = _find(recipeId, id);
    if (timer == null || !timer.isPaused) return null;
    final next = timer.copy(endsAt: _now().add(timer.remaining!), running: true);
    _titles[recipeId] = title;
    _replace(recipeId, next);
    return _schedule(recipeId, title, next);
  }

  /// Asks for the alarms of all running timers again (after a permission was given).
  Future<List<TimerAlertResult>> reschedule(String recipeId, String title) async {
    _titles[recipeId] = title;
    final now = _now();
    final results = <TimerAlertResult>[];
    for (final t in [...of(recipeId)]) {
      final current = _find(recipeId, t.id);
      if (current == null || current.isPaused || current.isFinished(now)) continue;
      results.add(await _schedule(recipeId, title, current));
    }
    return results;
  }

  Future<void> remove(String recipeId, int id) async {
    _put(recipeId, [for (final t in of(recipeId)) if (t.id != id) t]);
    await ref.read(timerAlertsProvider).cancel(id);
  }

  Future<void> removeAll(String recipeId) async {
    final ids = [for (final t in of(recipeId)) t.id];
    _put(recipeId, const []);
    final alerts = ref.read(timerAlertsProvider);
    for (final id in ids) {
      await alerts.cancel(id);
    }
  }

  /// Marks the timers that have just run out; true when there is at least one.
  bool noticeFinished(String recipeId) {
    final now = _now();
    bool fresh(CookingTimer t) => !t.noticed && t.isFinished(now);
    if (!of(recipeId).any(fresh)) return false;
    _put(recipeId, [for (final t in of(recipeId)) fresh(t) ? t.copy(noticed: true) : t]);
    return true;
  }
}

final cookingTimersProvider =
    NotifierProvider<CookingTimersNotifier, Map<String, List<CookingTimer>>>(CookingTimersNotifier.new);
