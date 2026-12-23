import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s5.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/platform/screen_awake.dart';
import '../../../core/platform/timer_alerts.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/motion.dart';
import '../../../core/widgets/widgets.dart';
import '../../planner/data/planner_providers.dart';
import '../data/seed_repository.dart';
import '../domain/cooking.dart';
import '../domain/recipe.dart';
import '../domain/step_timers.dart';
import 'cooking/cooking_timers.dart';
import 'cooking/finish_view.dart';
import 'cooking/step_page.dart';
import 'cooking/timer_cards.dart';

enum _Leave { stay, keep, stop }

/// Cooking mode: one step at a time in large text, timers taken from the text of
/// the step, the screen kept on. Always dark.
class CookingModeScreen extends ConsumerStatefulWidget {
  const CookingModeScreen({super.key, required this.recipeId, this.portions});

  final String recipeId;

  /// Portions the quantities and the water in the steps are counted for; the recipe's own when null.
  final int? portions;

  @override
  ConsumerState<CookingModeScreen> createState() => _CookingModeScreenState();
}

class _CookingModeScreenState extends ConsumerState<CookingModeScreen> with WidgetsBindingObserver {
  final _pages = PageController();
  int _step = 0;
  bool _done = false;
  Timer? _ticker;
  late final ScreenAwake _awake;

  // Each notice is shown at most once while the screen is open.
  bool _notificationsLine = false;
  bool _inexactSeen = false;
  bool _inexactLine = false;

  bool _asking = false;
  bool _leaving = false;

  CookingTimersNotifier get _controller => ref.read(cookingTimersProvider.notifier);

  DateTime _now() => ref.read(clockProvider)();

  @override
  void initState() {
    super.initState();
    _awake = ref.read(screenAwakeProvider);
    _awake.set(true);
    WidgetsBinding.instance.addObserver(this);
    // A timer may have run out while the screen was closed.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _evaluate();
      _restoreNotices();
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _pages.dispose();
    _awake.set(false);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _evaluate();
    if (_inexactLine) _checkExact();
    if (_notificationsLine) _checkNotifications();
  }

  void _evaluate() {
    if (!mounted) return;
    if (_controller.noticeFinished(widget.recipeId)) _buzz();
    setState(() {});
  }

  Future<void> _buzz() async {
    for (var i = 0; i < 3; i++) {
      await HapticFeedback.heavyImpact();
      await Future<void>.delayed(const Duration(milliseconds: 350));
    }
  }

  /// The ticker lives only while some running timer has not ended yet.
  void _syncTicker(List<CookingTimer> timers) {
    if (timers.any((t) => !t.isPaused && !t.noticed)) {
      _ticker ??= Timer.periodic(const Duration(seconds: 1), (_) => _evaluate());
    } else {
      _ticker?.cancel();
      _ticker = null;
    }
  }

  void _onAlert(TimerAlertResult? result) {
    if (!mounted) return;
    if (result == TimerAlertResult.noNotifications) {
      setState(() => _notificationsLine = true);
    } else if (result == TimerAlertResult.inexact && !_inexactSeen) {
      setState(() => _inexactSeen = _inexactLine = true);
    }
  }

  Future<void> _reschedule(String title) async {
    final results = await _controller.reschedule(widget.recipeId, title);
    results.forEach(_onAlert);
  }

  Future<void> _checkExact() async {
    final allowed = await ref.read(timerAlertsProvider).canScheduleExact();
    if (!mounted || !allowed || !_inexactLine) return;
    setState(() => _inexactLine = false);
    final recipe = ref.read(seedDataProvider).value?.recipesById[widget.recipeId];
    if (recipe != null) await _reschedule(recipe.title);
  }

  /// The line about the missing permission was shown and the permission is given now.
  Future<void> _notificationsGranted(String title) async {
    if (!mounted || !_notificationsLine) return;
    setState(() => _notificationsLine = false);
    await _reschedule(title);
  }

  Future<void> _checkNotifications() async {
    final allowed = await ref.read(timerAlertsProvider).notificationsAllowed();
    if (!mounted || !allowed) return;
    final recipe = ref.read(seedDataProvider).value?.recipesById[widget.recipeId];
    if (recipe != null) await _notificationsGranted(recipe.title);
  }

  /// Shows the notice when an earlier visit left a timer without permission.
  void _restoreNotices() {
    if (!mounted) return;
    final now = _now();
    final missing = _controller.of(widget.recipeId).any(
          (t) => !t.isPaused && !t.isFinished(now) && t.alert == TimerAlertResult.noNotifications,
        );
    if (!missing) return;
    setState(() => _notificationsLine = true);
    _checkNotifications();
  }

  Future<void> _start(Recipe recipe, StepTimer timer, int step) async {
    HapticFeedback.selectionClick();
    _onAlert(await _controller.start(widget.recipeId, recipe.title, timer, step: step));
  }

  void _goTo(BuildContext context, int step) {
    final duration = motion(context, Dur.change);
    if (duration == Duration.zero) {
      _pages.jumpToPage(step);
    } else {
      _pages.animateToPage(step, duration: duration, curve: Dur.changeCurve);
    }
  }

  Future<void> _confirmLeave(BuildContext context) async {
    if (_asking) return;
    final navigator = Navigator.of(context);
    final router = GoRouter.maybeOf(context);
    final now = _now();
    final unfinished = [
      for (final t in _controller.of(widget.recipeId))
        if (!t.isFinished(now)) t,
    ];
    var choice = _Leave.keep;
    if (unfinished.isNotEmpty) {
      _asking = true;
      final running = unfinished.where((t) => !t.isPaused).toList();
      final willRing = running.every(
        (t) => t.alert == TimerAlertResult.exact || t.alert == TimerAlertResult.inexact,
      );
      final answer = await showDialog<_Leave>(
        context: context,
        builder: (context) => AlertDialog(
          scrollable: true,
          title: const Text(SS5.leaveTitle),
          content: Text(
            running.isEmpty ? SS5.leavePaused : (willRing ? SS5.leaveWillRing : SS5.leaveWontRing),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, _Leave.stay), child: const Text(SS5.stay)),
            TextButton(onPressed: () => Navigator.pop(context, _Leave.keep), child: const Text(SS5.leave)),
            TextButton(onPressed: () => Navigator.pop(context, _Leave.stop), child: const Text(SS5.stopAndLeave)),
          ],
        ),
      );
      _asking = false;
      choice = answer ?? _Leave.stay;
    }
    if (!mounted || choice == _Leave.stay) return;
    if (choice == _Leave.stop) unawaited(_controller.removeAll(widget.recipeId));
    setState(() => _leaving = true);
    // pop(), not maybePop(): the question has been answered.
    if (navigator.canPop()) {
      navigator.pop();
    } else {
      router?.go('/today');
    }
  }

  /// The close button. A screen with nothing under it (opened by a link) goes to today.
  void _close(BuildContext context) {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.maybePop();
    } else if (_controller.of(widget.recipeId).any((t) => !t.isFinished(_now()))) {
      _confirmLeave(context);
    } else {
      GoRouter.maybeOf(context)?.go('/today');
    }
  }

  @override
  Widget build(BuildContext context) {
    // Watched here: `ref.watch` must not be called from the builder below.
    final seed = ref.watch(seedDataProvider);
    final timers = ref.watch(cookingTimersProvider)[widget.recipeId] ?? const <CookingTimer>[];
    final now = ref.watch(clockProvider)();
    _syncTicker(timers);

    return Theme(
      data: AppTheme.dark(),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light,
        // Snack bars stay inside the dark theme too.
        child: ScaffoldMessenger(
          child: Builder(builder: (context) => _screen(context, seed, timers, now)),
        ),
      ),
    );
  }

  /// [context] is below the dark theme, so dialogs and sheets opened from it are dark.
  Widget _screen(
    BuildContext context,
    AsyncValue<SeedData> seed,
    List<CookingTimer> timers,
    DateTime now,
  ) {
    final unfinished = timers.any((t) => !t.isFinished(now));

    final data = seed.value;
    final Widget body;
    if (data == null) {
      body = _plain(
        context,
        seed.hasError
            ? ErrorState(
                onRetry: () {
                  ref.invalidate(baseSeedProvider);
                  ref.invalidate(seedDataProvider);
                },
              )
            : const SkeletonList(),
      );
    } else {
      final recipe = data.recipesById[widget.recipeId];
      if (recipe == null) {
        body = _plain(context, const EmptyState(title: S.nothingFound));
      } else if (recipe.steps.isEmpty) {
        body = _plain(context, const EmptyState(title: SS5.noSteps));
      } else {
        body = _cooking(context, recipe, data, timers, now);
      }
    }

    return PopScope(
      canPop: _leaving || !unfinished,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave(context);
      },
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        body: body,
      ),
    );
  }

  Widget _closeButton(BuildContext context) => IconButton(
        tooltip: SS5.close,
        icon: const Icon(Icons.close_rounded),
        onPressed: () => _close(context),
      );

  Widget _plain(BuildContext context, Widget child) => SafeArea(
        child: Column(
          children: [
            Align(alignment: Alignment.centerLeft, child: _closeButton(context)),
            Expanded(child: child),
          ],
        ),
      );

  Widget _cooking(
    BuildContext context,
    Recipe recipe,
    SeedData data,
    List<CookingTimer> timers,
    DateTime now,
  ) {
    final portions = widget.portions ?? recipe.servings;

    if (_done) {
      return SafeArea(
        bottom: false,
        child: Column(
          children: [
            Align(alignment: Alignment.centerLeft, child: _closeButton(context)),
            Expanded(
              child: FinishView(
                recipe: recipe,
                portions: portions,
                catalog: data.ingredients,
                timers: timers.isEmpty ? null : _timerSection(recipe, timers, now),
                onClose: () => _close(context),
              ),
            ),
          ],
        ),
      );
    }

    final total = recipe.steps.length;
    final step = _step.clamp(0, total - 1);
    final names = {for (final e in data.ingredients.entries) e.key: e.value.name};
    // A time of this step that already has a timer is not offered again.
    final suggested = [
      for (final s in timersIn(renderStep(recipe.steps[step], portions, recipe.servings)))
        if (!timers.any((t) => t.step == step && t.timer == s)) s,
    ];
    final buttonStyle = FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(56),
      padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.md),
    );

    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            _header(context, recipe, portions, names, step),
            _progress(context, step, total),
            Expanded(
              child: PageView.builder(
                controller: _pages,
                itemCount: total,
                onPageChanged: (i) => setState(() => _step = i),
                itemBuilder: (context, i) => StepPage(
                  text: renderStep(recipe.steps[i], portions, recipe.servings),
                  recipe: recipe,
                  portions: portions,
                  names: names,
                  current: i == step,
                  onProducts: () => _showIngredients(context, recipe, portions, names, i),
                ),
              ),
            ),
            ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: constraints.maxHeight *
                    (MediaQuery.textScalerOf(context).scale(10) > 11.5 ? 0.3 : 0.45),
              ),
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
                child: _timerSection(recipe, timers, now, step: step, suggested: suggested),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(Gap.lg),
              child: Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      key: const ValueKey('cook_prev'),
                      style: buttonStyle,
                      onPressed: step == 0 ? null : () => _goTo(context, step - 1),
                      child: const Text(S.cookPrev, textAlign: TextAlign.center),
                    ),
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: FilledButton(
                      key: const ValueKey('cook_next'),
                      style: buttonStyle,
                      onPressed: step == total - 1
                          ? () => setState(() => _done = true)
                          : () => _goTo(context, step + 1),
                      child: Text(step == total - 1 ? S.cookFinish : S.cookNext, textAlign: TextAlign.center),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showIngredients(
    BuildContext context,
    Recipe recipe,
    int portions,
    Map<String, String> names,
    int step,
  ) {
    showOSheet<void>(
      context,
      title: S.cookIngredients,
      child: IngredientList(
        recipe: recipe,
        portions: portions,
        names: names,
        stepText: renderStep(recipe.steps[step], portions, recipe.servings),
      ),
    );
  }

  Widget _header(BuildContext context, Recipe recipe, int portions, Map<String, String> names, int step) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
      child: Row(
        children: [
          _closeButton(context),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                SS5.step(step + 1, recipe.steps.length),
                style: AppText.of(context).stepNumber,
              ),
            ),
          ),
          IconButton(
            key: const ValueKey('cook_ingredients'),
            tooltip: S.cookIngredients,
            icon: const Icon(Icons.list_alt_rounded),
            onPressed: () => _showIngredients(context, recipe, portions, names, step),
          ),
        ],
      ),
    );
  }

  Widget _progress(BuildContext context, int step, int total) {
    final scheme = Theme.of(context).colorScheme;
    final colors = AppColors.of(context);
    return Semantics(
      label: SS5.progress(step + 1, total),
      container: true,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
        child: Row(
          children: [
            for (var i = 0; i < total; i++)
              Expanded(
                child: Container(
                  height: Gap.xs,
                  margin: EdgeInsets.only(left: i == 0 ? 0 : Gap.xs),
                  decoration: BoxDecoration(
                    color: i <= step ? scheme.primary : colors.highlight,
                    borderRadius: BorderRadius.circular(Radii.badge),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// Suggested timers of the step, notices about alarms and the timer cards.
  Widget _timerSection(
    Recipe recipe,
    List<CookingTimer> timers,
    DateTime now, {
    int step = 0,
    List<StepTimer> suggested = const [],
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (suggested.isNotEmpty)
          Wrap(
            spacing: Gap.sm,
            children: [
              for (final t in suggested)
                ActionChip(
                  key: ValueKey('timer_${t.seconds}'),
                  avatar: const Icon(Icons.timer_rounded),
                  label: Text(S.cookTimer(t.label)),
                  onPressed: () => _start(recipe, t, step),
                ),
            ],
          ),
        if (_notificationsLine)
          _notice(SS5.noNotifications, SS5.allow, () async {
            final ok = await ref.read(timerAlertsProvider).allowNotifications();
            if (ok) await _notificationsGranted(recipe.title);
          }),
        if (timers.any((t) => t.alert == TimerAlertResult.unavailable && !t.isFinished(now)))
          Padding(
            padding: const EdgeInsets.only(top: Gap.sm),
            child: Text(SS5.keepScreenOn),
          ),
        if (_inexactLine)
          _notice(SS5.inexact, SS5.enable, () => ref.read(timerAlertsProvider).openExactAlarmSettings()),
        if (timers.isNotEmpty) ...[
          const SizedBox(height: Gap.sm),
          TimerStrip(
            timers: timers,
            now: now,
            onPause: (id) => _controller.pause(widget.recipeId, id),
            onResume: (id) async => _onAlert(await _controller.resume(widget.recipeId, recipe.title, id)),
            onRemove: (id) => _controller.remove(widget.recipeId, id),
          ),
        ],
      ],
    );
  }

  Widget _notice(String text, String action, VoidCallback onPressed) => Padding(
        padding: const EdgeInsets.only(top: Gap.sm),
        child: Wrap(
          spacing: Gap.sm,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            Text(text),
            TextButton(onPressed: onPressed, child: Text(action)),
          ],
        ),
      );
}
