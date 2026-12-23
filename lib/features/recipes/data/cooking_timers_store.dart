import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/platform/timer_alerts.dart';
import '../../../core/storage/safe_prefs.dart';
import '../domain/cooking_timer.dart';
import '../domain/step_timers.dart';

/// SharedPreferences key of the cooking timers that survive an app restart.
const cookingTimersKey = 'cooking_timers_v1';

/// Timers and recipe titles read at launch. Empty when nothing was restored.
class RestoredTimers {
  const RestoredTimers({this.timers = const {}, this.titles = const {}, this.boot});

  final Map<String, List<CookingTimer>> timers;
  final Map<String, String> titles;

  /// Device boot count at launch; null when unknown.
  final int? boot;
}

/// Overridden at launch in `bootstrap()` with the result of [loadCookingTimers].
final restoredCookingTimersProvider = Provider<RestoredTimers>((ref) => const RestoredTimers());

/// Reads the stored timers. Never throws: a broken value is dropped, a broken entry is skipped.
/// Timers are dropped when the phone rebooted (the alarms are gone), and running timers
/// whose end has passed. Paused timers are kept. The cleaned value is written back.
Future<RestoredTimers> loadCookingTimers({required DateTime now, required int? boot}) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.get(cookingTimersKey);
    if (raw == null) return RestoredTimers(boot: boot);
    if (raw is! String) {
      await writeSafe(prefs, cookingTimersKey, null);
      return RestoredTimers(boot: boot);
    }
    final root = _decode(raw);
    if (root is! Map) {
      await saveCookingTimers(const {}, const {}, boot);
      return RestoredTimers(boot: boot);
    }
    final storedBoot = root['boot'];
    if (storedBoot is int && boot != null && storedBoot != boot) {
      // The phone rebooted: the alarms behind these timers are gone.
      await saveCookingTimers(const {}, const {}, boot);
      return RestoredTimers(boot: boot);
    }
    final timers = <String, List<CookingTimer>>{};
    final titles = <String, String>{};
    final recipes = root['recipes'];
    if (recipes is Map) {
      for (final entry in recipes.entries) {
        final recipeId = entry.key;
        final value = entry.value;
        if (recipeId is! String || value is! Map) continue;
        final title = value['title'];
        final list = value['timers'];
        if (title is! String || list is! List) continue;
        final kept = <CookingTimer>[];
        for (final item in list) {
          final timer = _parseTimer(item);
          if (timer == null) continue;
          // A running timer whose end has passed rang while the app was closed.
          if (timer.remaining == null && !timer.endsAt.isAfter(now)) continue;
          kept.add(timer);
        }
        if (kept.isEmpty) continue;
        timers[recipeId] = kept;
        titles[recipeId] = title;
      }
    }
    await saveCookingTimers(timers, titles, boot);
    return RestoredTimers(timers: timers, titles: titles, boot: boot);
  } catch (_) {
    return RestoredTimers(boot: boot);
  }
}

Object? _decode(String raw) {
  try {
    return jsonDecode(raw);
  } on FormatException {
    return null;
  }
}

CookingTimer? _parseTimer(Object? item) {
  if (item is! Map) return null;
  final id = item['id'];
  final seconds = item['seconds'];
  final step = item['step'];
  final endsAt = item['endsAt'];
  final remainingMs = item['remaining'];
  final alertName = item['alert'];
  if (id is! int || seconds is! int || step is! int || endsAt is! int) return null;
  if (seconds < 1) return null;
  if (remainingMs != null && remainingMs is! int) return null;
  TimerAlertResult? alert;
  if (alertName is String) {
    for (final value in TimerAlertResult.values) {
      if (value.name == alertName) alert = value;
    }
  }
  return CookingTimer(
    id: id,
    timer: StepTimer(seconds),
    step: step,
    endsAt: DateTime.fromMillisecondsSinceEpoch(endsAt),
    remaining: remainingMs is int ? Duration(milliseconds: remainingMs) : null,
    alert: alert,
  );
}

/// Stores the timers of all recipes with their titles; removes the key when there are none.
Future<void> saveCookingTimers(
  Map<String, List<CookingTimer>> timers,
  Map<String, String> titles,
  int? boot,
) async {
  final prefs = await SharedPreferences.getInstance();
  final recipes = <String, Object>{};
  for (final entry in timers.entries) {
    final title = titles[entry.key];
    if (entry.value.isEmpty || title == null) continue;
    recipes[entry.key] = {
      'title': title,
      'timers': [for (final t in entry.value) _encodeTimer(t)],
    };
  }
  if (recipes.isEmpty) {
    await writeSafe(prefs, cookingTimersKey, null);
    return;
  }
  await writeSafe(prefs, cookingTimersKey, jsonEncode({'boot': boot, 'recipes': recipes}));
}

Map<String, Object?> _encodeTimer(CookingTimer t) => {
      'id': t.id,
      'seconds': t.timer.seconds,
      'step': t.step,
      'endsAt': t.endsAt.millisecondsSinceEpoch,
      if (t.remaining != null) 'remaining': t.remaining!.inMilliseconds,
      if (t.alert != null) 'alert': t.alert!.name,
    };
