import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/platform/timer_alerts.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/recipes/data/cooking_timers_store.dart';
import 'package:my_app/features/recipes/domain/step_timers.dart';
import 'package:my_app/features/recipes/presentation/cooking/cooking_timers.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _now = DateTime(2026, 10, 22, 12);

Future<String?> _stored() async => (await SharedPreferences.getInstance()).get(cookingTimersKey) as String?;

Future<void> _settle() => Future<void>.delayed(const Duration(milliseconds: 30));

String _json(Object value) => jsonEncode(value);

Map<String, Object?> _entry(int id, {int? endsAtMs, int? remainingMs}) => {
      'id': id,
      'seconds': 120,
      'step': 1,
      'endsAt': endsAtMs ?? _now.add(const Duration(minutes: 2)).millisecondsSinceEpoch,
      'remaining': ?remainingMs,
    };

void main() {
  test('store round trip keeps running and paused timers with titles and boot', () async {
    SharedPreferences.setMockInitialValues({});
    final running = CookingTimer(
      id: 1,
      timer: const StepTimer(120),
      step: 1,
      endsAt: _now.add(const Duration(minutes: 2)),
      alert: TimerAlertResult.exact,
    );
    final paused = CookingTimer(
      id: 2,
      timer: const StepTimer(300),
      step: 2,
      endsAt: _now,
      remaining: const Duration(seconds: 90),
      alert: TimerAlertResult.inexact,
    );
    await saveCookingTimers({'pancakes': [running, paused]}, {'pancakes': 'Млинці'}, 7);

    final r = await loadCookingTimers(now: _now, boot: 7);
    expect(r.boot, 7);
    expect(r.titles, {'pancakes': 'Млинці'});
    final list = r.timers['pancakes']!;
    expect(list.map((t) => t.id), [1, 2]);
    expect(list[0].endsAt, running.endsAt);
    expect(list[0].timer.seconds, 120);
    expect(list[0].alert, TimerAlertResult.exact);
    expect(list[0].isPaused, isFalse);
    expect(list[1].remaining, const Duration(seconds: 90));
    expect(list[1].step, 2);
    expect(list[1].alert, TimerAlertResult.inexact);
  });

  test('a corrupt stored value gives no timers and does not throw', () async {
    SharedPreferences.setMockInitialValues({cookingTimersKey: '{not json'});
    final r = await loadCookingTimers(now: _now, boot: 7);
    expect(r.timers, isEmpty);
    expect(r.titles, isEmpty);
    expect(await _stored(), isNull);
  });

  test('a value of the wrong type gives no timers and is removed', () async {
    SharedPreferences.setMockInitialValues({cookingTimersKey: 5});
    final r = await loadCookingTimers(now: _now, boot: 7);
    expect(r.timers, isEmpty);
    expect(await _stored(), isNull);
  });

  test('invalid single entries are skipped, the valid ones kept', () async {
    SharedPreferences.setMockInitialValues({
      cookingTimersKey: _json({
        'boot': 7,
        'recipes': {
          'pancakes': {
            'title': 'Млинці',
            'timers': [
              {'id': 'bad'},
              _entry(5),
              'nonsense',
            ],
          },
          'soup': {'title': 42, 'timers': [_entry(6)]},
        },
      }),
    });
    final r = await loadCookingTimers(now: _now, boot: 7);
    expect(r.timers.keys, ['pancakes']);
    expect(r.timers['pancakes']!.map((t) => t.id), [5]);
  });

  test('expired running timers are dropped, paused ones kept', () async {
    final past = _now.subtract(const Duration(hours: 1)).millisecondsSinceEpoch;
    SharedPreferences.setMockInitialValues({
      cookingTimersKey: _json({
        'boot': null,
        'recipes': {
          'pancakes': {
            'title': 'Млинці',
            'timers': [
              _entry(1, endsAtMs: past),
              _entry(2, endsAtMs: past, remainingMs: 30000),
            ],
          },
          'soup': {
            'title': 'Борщ',
            'timers': [_entry(3, endsAtMs: past)],
          },
        },
      }),
    });
    final r = await loadCookingTimers(now: _now, boot: 7);
    expect(r.timers.keys, ['pancakes']);
    expect(r.timers['pancakes']!.map((t) => t.id), [2]);
    expect(r.timers['pancakes']!.single.remaining, const Duration(seconds: 30));
    expect(r.titles.containsKey('soup'), isFalse);
  });

  test('timers of another boot are dropped and the key is removed', () async {
    SharedPreferences.setMockInitialValues({});
    await saveCookingTimers(
      {
        'pancakes': [
          CookingTimer(id: 1, timer: const StepTimer(120), step: 1, endsAt: _now.add(const Duration(minutes: 2))),
        ],
      },
      {'pancakes': 'Млинці'},
      7,
    );
    final r = await loadCookingTimers(now: _now, boot: 8);
    expect(r.timers, isEmpty);
    expect(r.boot, 8);
    expect(await _stored(), isNull);
  });

  test('notifier restores the timers and titles it was given', () async {
    final restored = RestoredTimers(
      timers: {
        'pancakes': [
          CookingTimer(id: 1, timer: const StepTimer(120), step: 1, endsAt: _now.add(const Duration(minutes: 2))),
        ],
      },
      titles: const {'pancakes': 'Млинці'},
      boot: 7,
    );
    final container = ProviderContainer(overrides: [
      restoredCookingTimersProvider.overrideWithValue(restored),
      clockProvider.overrideWithValue(() => _now),
    ]);
    addTearDown(container.dispose);
    expect(container.read(cookingTimersProvider)['pancakes']!.single.id, 1);
    expect(container.read(cookingTimersProvider.notifier).titleOf('pancakes'), 'Млинці');
  });

  test('notifier writes on start and removes the key after removeAll', () async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(overrides: [
      clockProvider.overrideWithValue(() => _now),
    ]);
    addTearDown(container.dispose);
    final notifier = container.read(cookingTimersProvider.notifier);

    await notifier.start('pancakes', 'Млинці', const StepTimer(120), step: 1);
    await _settle();
    final saved = await _stored();
    expect(saved, isNotNull);
    final data = jsonDecode(saved!) as Map<String, dynamic>;
    expect((data['recipes'] as Map)['pancakes']['title'], 'Млинці');
    expect(notifier.titleOf('pancakes'), 'Млинці');

    await notifier.removeAll('pancakes');
    await _settle();
    expect(await _stored(), isNull);
  });
}
