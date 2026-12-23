import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/strings.dart';
import '../data/planner_providers.dart';
import '../domain/meal_plan.dart';
import 'date_labels.dart';

/// Day / week / month switch with previous and next arrows. The period is
/// shared by the plan, shopping and budget screens.
class PeriodHeader extends ConsumerWidget {
  const PeriodHeader({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final view = ref.watch(plannerViewProvider);
    final notifier = ref.read(plannerViewProvider.notifier);
    final today = ref.watch(todayProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Three segments share 288 dp on the narrowest phone.
        MediaQuery.withClampedTextScaling(
          maxScaleFactor: 1.3,
          child: SegmentedButton<PlanPeriod>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: PlanPeriod.day, label: _segmentLabel(S.periodDay)),
              ButtonSegment(value: PlanPeriod.week, label: _segmentLabel(S.periodWeek)),
              ButtonSegment(value: PlanPeriod.month, label: _segmentLabel(S.periodMonth)),
            ],
            selected: {view.period},
            onSelectionChanged: (s) => notifier.setPeriod(s.first),
          ),
        ),
        Row(
          children: [
            IconButton(
              tooltip: S.prevPeriod,
              onPressed: () => notifier.shift(-1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            Expanded(
              child: Text(
                _title(view.period, view.range, today),
                style: Theme.of(context).textTheme.titleMedium,
                textAlign: TextAlign.center,
              ),
            ),
            IconButton(
              tooltip: S.nextPeriod,
              onPressed: () => notifier.shift(1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),
        if (!view.range.contains(today))
          Center(
            child: TextButton(onPressed: notifier.goToToday, child: const Text(SS2.today)),
          ),
      ],
    );
  }

  /// Segment label that shrinks to fit instead of wrapping.
  static Widget _segmentLabel(String text) => FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(text, maxLines: 1, softWrap: false),
      );

  /// Day title: weekday, day and month, with the year only when it is not the
  /// current year. Week and month keep [rangeTitle].
  static String _title(PlanPeriod period, DateRange range, DateTime today) {
    if (period != PlanPeriod.day) return rangeTitle(period, range);
    final start = range.start;
    final base = '${weekdayFull(start)}, ${dayMonth(start)}';
    return start.year == today.year ? base : '$base ${start.year}';
  }
}
