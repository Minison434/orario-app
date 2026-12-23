import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/widgets/widgets.dart';
import '../data/planner_providers.dart';
import '../domain/meal_plan.dart';
import 'date_labels.dart';
import '../../../core/l10n/s_q1.dart';

/// Calendar grid (Monday first). A dot stands for a meal with a dish (at most
/// three); tapping a day opens it in the day view.
class MonthView extends ConsumerWidget {
  const MonthView({super.key, required this.range});

  final DateRange range;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final plan = ref.watch(mealPlanProvider).value;
    final today = ref.watch(todayProvider);
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final leading = range.start.weekday - 1;
    final cells = leading + range.days;
    final rows = (cells / 7).ceil();

    // Seven columns are narrow: the text in them grows only a little.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        children: [
          Row(
            children: [
              for (final d in weekdaysShort)
                Expanded(
                  child: Center(child: Text(d, style: text.labelMedium)),
                ),
            ],
          ),
          const SizedBox(height: Gap.xs),
          for (var r = 0; r < rows; r++)
            Row(
              children: [
                for (var c = 0; c < 7; c++)
                  Expanded(
                    child: _cell(
                      ref,
                      index: r * 7 + c - leading,
                      plan: plan,
                      today: today,
                      scheme: scheme,
                      text: text,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _cell(
    WidgetRef ref, {
    required int index,
    required MealPlan? plan,
    required DateTime today,
    required ColorScheme scheme,
    required TextTheme text,
  }) {
    const height = 56.0;
    if (index < 0 || index >= range.days) return const SizedBox(height: height);
    final day = DateTime.utc(range.start.year, range.start.month, range.start.day + index);
    final entries = plan?.entriesOn(day) ?? const <PlanEntry>[];
    final meals = {for (final e in entries) e.meal}.length;
    final isToday = day == today;
    void open() => ref.read(plannerViewProvider.notifier).goToDay(day);

    return Semantics(
      button: true,
      label: '${dayMonth(day)}${SQ1.dishesSuffix(entries.length)}',
      excludeSemantics: true,
      onTap: open,
      child: InkWell(
        borderRadius: BorderRadius.circular(Radii.field),
        onTap: open,
        child: SizedBox(
          height: height,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: isToday
                    ? BoxDecoration(shape: BoxShape.circle, color: scheme.primary)
                    : null,
                child: Text(
                  '${day.day}',
                  style: text.bodyLarge?.copyWith(color: isToday ? scheme.onPrimary : null),
                ),
              ),
              const SizedBox(height: Gap.xs),
              SizedBox(
                height: 6,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < meals && i < 3; i++)
                      // The padding keeps the equal keys of the dots apart.
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 1),
                        child: DecoratedBox(
                          key: const ValueKey('month_dot'),
                          decoration: BoxDecoration(shape: BoxShape.circle, color: scheme.primary),
                          child: const SizedBox.square(dimension: 6),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
