import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/s_s5.dart';
import '../../../../core/platform/timer_alerts.dart';
import '../../../../core/router/app_router.dart';
import '../../data/cooking_timers_store.dart';
import 'cooking_timers.dart';

/// Shows a banner about the cooking timers restored at launch. Their alarms are asked
/// again here, because a force stop of the app cancels them. Nothing is shown when no
/// timers were restored.
class RunningTimersNotice extends ConsumerStatefulWidget {
  const RunningTimersNotice({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<RunningTimersNotice> createState() => _RunningTimersNoticeState();
}

class _RunningTimersNoticeState extends ConsumerState<RunningTimersNotice> {
  ScaffoldMessengerState? _messenger;
  GoRouter? _router;
  ProviderSubscription<Map<String, List<CookingTimer>>>? _sub;

  // Recipes restored at launch, the one ending first at the top.
  List<String> _queue = const [];
  Map<String, String> _titles = const {};

  // The recipe shown in the banner now.
  String? _shown;

  @override
  void initState() {
    super.initState();
    final restored = ref.read(restoredCookingTimersProvider);
    if (restored.timers.isEmpty) return;
    _queue = _queueOf(restored.timers);
    _titles = restored.titles;
    _router = ref.read(routerProvider);
    _router!.routerDelegate.addListener(_onRoute);
    _sub = ref.listenManual(cookingTimersProvider, (_, next) {
      final id = _shown;
      if (id != null && (next[id] ?? const <CookingTimer>[]).isEmpty) _hide();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _start());
  }

  @override
  void dispose() {
    _router?.routerDelegate.removeListener(_onRoute);
    _sub?.close();
    super.dispose();
  }

  static List<String> _queueOf(Map<String, List<CookingTimer>> timers) {
    final ids = [
      for (final e in timers.entries)
        if (e.value.isNotEmpty) e.key,
    ];
    DateTime? endOf(String id) {
      DateTime? end;
      for (final t in timers[id]!) {
        if (t.isPaused) continue;
        if (end == null || t.endsAt.isBefore(end)) end = t.endsAt;
      }
      return end;
    }

    ids.sort((a, b) {
      final ea = endOf(a);
      final eb = endOf(b);
      if (ea == null && eb == null) return 0;
      if (ea == null) return 1;
      if (eb == null) return -1;
      return ea.compareTo(eb);
    });
    return ids;
  }

  Future<void> _start() async {
    if (!mounted) return;
    final restored = ref.read(restoredCookingTimersProvider);
    final notifier = ref.read(cookingTimersProvider.notifier);
    for (final entry in restored.timers.entries) {
      final alarmed = entry.value.any(
        (t) => t.alert == TimerAlertResult.exact || t.alert == TimerAlertResult.inexact,
      );
      if (alarmed) await notifier.reschedule(entry.key, _titles[entry.key] ?? '');
    }
    if (!mounted) return;
    _messenger = ScaffoldMessenger.of(context);
    _showNext();
  }

  String? _firstWithTimers(Map<String, List<CookingTimer>> timers) {
    for (final id in _queue) {
      if ((timers[id] ?? const <CookingTimer>[]).isNotEmpty) return id;
    }
    return null;
  }

  void _showNext() {
    final messenger = _messenger;
    if (messenger == null || !mounted) return;
    final timers = ref.read(cookingTimersProvider);
    final next = _firstWithTimers(timers);
    if (next == null) {
      _shown = null;
      return;
    }
    final id = next;
    _shown = id;
    final list = timers[id]!;
    final title = ref.read(cookingTimersProvider.notifier).titleOf(id);
    final running = [for (final t in list) if (!t.isPaused) t.endsAt];
    final text = running.isEmpty
        ? SS5.timerPaused(title)
        : SS5.timerRunning(title, _hhmm(running.reduce((a, b) => a.isBefore(b) ? a : b)));
    messenger.clearMaterialBanners();
    messenger.showMaterialBanner(
      MaterialBanner(
        content: Text(text),
        actions: [
          TextButton(onPressed: () => _stop(id), child: Text(SS5.stopTimers)),
          TextButton(onPressed: () => _open(id), child: Text(SS5.openTimers)),
        ],
      ),
    );
  }

  Future<void> _stop(String id) async {
    _hide();
    await ref.read(cookingTimersProvider.notifier).removeAll(id);
    _showNext();
  }

  void _open(String id) {
    _hide();
    ref.read(routerProvider).push('/cook/$id');
  }

  void _hide() {
    _messenger?.clearMaterialBanners();
    _shown = null;
  }

  String _top() {
    final matches = _router!.routerDelegate.currentConfiguration;
    if (matches.matches.isEmpty) return '';
    final last = matches.last;
    return last is ImperativeRouteMatch ? last.matches.uri.toString() : matches.uri.toString();
  }

  void _onRoute() {
    if (_top().startsWith('/cook')) _hide();
  }

  static String _hhmm(DateTime t) =>
      '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) => widget.child;
}
