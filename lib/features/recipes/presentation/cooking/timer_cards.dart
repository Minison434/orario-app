import 'package:flutter/material.dart';

import '../../../../core/l10n/s_s5.dart';
import '../../../../core/l10n/strings.dart';
import '../../../../core/widgets/widgets.dart';
import 'cooking_timers.dart';

String _mmss(int seconds) {
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  final s = seconds % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
}

/// One card takes the whole width; several form a strip where the next one peeks in.
class TimerStrip extends StatelessWidget {
  const TimerStrip({
    super.key,
    required this.timers,
    required this.now,
    required this.onPause,
    required this.onResume,
    required this.onRemove,
  });

  final List<CookingTimer> timers;
  final DateTime now;
  final ValueChanged<int> onPause;
  final ValueChanged<int> onResume;
  final ValueChanged<int> onRemove;

  Widget _card(CookingTimer t) => _TimerCard(
        key: ValueKey(t.id),
        timer: t,
        now: now,
        onPause: () => onPause(t.id),
        onResume: () => onResume(t.id),
        onRemove: () => onRemove(t.id),
      );

  @override
  Widget build(BuildContext context) {
    if (timers.length == 1) return _card(timers.single);
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (i, t) in timers.indexed)
              Padding(
                padding: EdgeInsets.only(left: i == 0 ? 0 : Gap.sm),
                child: SizedBox(width: constraints.maxWidth * 0.82, child: _card(t)),
              ),
          ],
        ),
      ),
    );
  }
}

class _TimerCard extends StatelessWidget {
  const _TimerCard({
    super.key,
    required this.timer,
    required this.now,
    required this.onPause,
    required this.onResume,
    required this.onRemove,
  });

  final CookingTimer timer;
  final DateTime now;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final finished = timer.isFinished(now);
    final left = timer.left(now);
    // Rounded up, so a timer just started shows its full time.
    final seconds = (left.inMilliseconds + 999) ~/ 1000;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: finished ? theme.colorScheme.primaryContainer : colors.card,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Border.all(color: finished ? theme.colorScheme.primary : colors.hairline),
      ),
      child: Padding(
        padding: const EdgeInsets.all(Gap.md),
        child: finished
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    S.cookTimerDone(timer.timer.label),
                    style: theme.textTheme.titleLarge?.copyWith(color: theme.colorScheme.onPrimaryContainer),
                  ),
                  const SizedBox(height: Gap.sm),
                  FilledButton(
                    key: const ValueKey('timer_stop'),
                    onPressed: onRemove,
                    child: const Text(SS5.stopDone, textAlign: TextAlign.center),
                  ),
                ],
              )
            : Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(_mmss(seconds), style: AppText.of(context).timer),
                        ),
                        Text(timer.timer.label, style: theme.textTheme.labelMedium),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: timer.isPaused ? SS5.resume : SS5.pause,
                    icon: Icon(timer.isPaused ? Icons.play_arrow_rounded : Icons.pause_rounded),
                    onPressed: timer.isPaused ? onResume : onPause,
                  ),
                  IconButton(
                    key: const ValueKey('timer_stop'),
                    tooltip: SS5.reset,
                    icon: const Icon(Icons.replay_rounded),
                    onPressed: onRemove,
                  ),
                ],
              ),
      ),
    );
  }
}
