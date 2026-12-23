import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../data/planner_providers.dart';
import '../domain/copy_day.dart';
import '../domain/meal_plan.dart';
import 'date_labels.dart';
import 'plan_actions.dart';

/// Copies the dishes of [day] to other days. A bottom sheet offers ready-made
/// sets of days and a "pick dates" calendar. Copying only adds dishes; a
/// message with "Undo" follows.
Future<void> showCopyDaySheet(BuildContext context, WidgetRef ref, DateTime day) async {
  // Taken before any await: the caller may be gone when the sheet closes.
  final messenger = ScaffoldMessenger.of(context);
  final notifier = ref.read(mealPlanProvider.notifier);
  final dishes = ref.read(mealPlanProvider).value?.entriesOn(day).length ?? 0;
  final today = ref.read(todayProvider);
  final targets = await showOSheetBuilder<List<DateTime>>(
    context,
    (_) => _CopyDaySheet(day: day, today: today),
  );
  if (targets == null) return;
  // Every day of the choice has passed: nothing to copy to.
  if (targets.isEmpty) {
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(const SnackBar(content: Text(SS2.daysPassed), persist: false));
    return;
  }

  var added = <PlanEntry>[];
  if (!await guardPlanSave(
      messenger, () async => added = await notifier.copyDay(day, targets))) {
    return;
  }
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(SnackBar(
    content: Text(added.isEmpty ? S.copyNothingNew : S.copiedTo(dishes, targets.length)),
    persist: false,
    duration: const Duration(seconds: 6),
    action: added.isEmpty
        ? null
        : SnackBarAction(
            label: SS2.undo,
            onPressed: () => guardPlanSave(messenger, () => notifier.removeEntries(added)),
          ),
  ));
}

class _CopyDaySheet extends StatefulWidget {
  const _CopyDaySheet({required this.day, required this.today});

  final DateTime day;

  /// Days before this one are never copied to.
  final DateTime today;

  @override
  State<_CopyDaySheet> createState() => _CopyDaySheetState();
}

class _CopyDaySheetState extends State<_CopyDaySheet> {
  bool _picking = false;
  final Set<DateTime> _picked = {};

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final day = widget.day;

    ListTile option(String title, CopyScope scope) {
      // Days that have passed are left out; an option with none left returns an empty list.
      final dates = [
        for (final d in copyTargets(scope, day))
          if (!d.isBefore(dateOnly(widget.today))) d,
      ];
      return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.event_repeat_rounded),
        title: Text(title),
        // No future dates: no subtitle, the tap still says the days have passed.
        subtitle: dates.isEmpty ? null : Text(S.copyDaysCount(dates.length)),
        onTap: () => Navigator.of(context).pop(dates),
      );
    }

    return OSheet(
      title: S.copyDayTitle,
      actionBar: _picking
          ? ActionBar(
              primaryLabel: S.copyButton,
              onPrimary: _picked.isEmpty
                  ? null
                  : () => Navigator.of(context).pop(_picked.toList()..sort()),
              secondaryLabel: S.cancel,
              onSecondary: () => setState(() => _picking = false),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${weekdayFull(day)}, ${dayMonth(day)}. ${S.copyDayHint}',
            style: text.bodySmall,
          ),
          const SizedBox(height: Gap.sm),
          if (!_picking) ...[
            option(S.copyOtherDaysOfWeek, CopyScope.otherDaysOfWeek),
            option(S.copySameWeekday, CopyScope.sameWeekdayOfMonth),
            option(S.copyOtherDaysOfMonth, CopyScope.otherDaysOfMonth),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.calendar_month_rounded),
              title: const Text(S.copyPickDates),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => setState(() => _picking = true),
            ),
          ] else ...[
            _DaysGrid(
              source: day,
              today: widget.today,
              picked: _picked,
              onToggle: (d) => setState(() => _picked.contains(d) ? _picked.remove(d) : _picked.add(d)),
            ),
            const SizedBox(height: Gap.sm),
            Text(S.selectedDays(_picked.length), style: text.bodyMedium),
          ],
        ],
      ),
    );
  }
}

/// A month calendar where each day is tapped to select it. The month can be
/// changed, so a whole month can be planned from one day.
class _DaysGrid extends StatefulWidget {
  const _DaysGrid({
    required this.source,
    required this.today,
    required this.picked,
    required this.onToggle,
  });

  final DateTime source;
  final DateTime today;
  final Set<DateTime> picked;
  final ValueChanged<DateTime> onToggle;

  @override
  State<_DaysGrid> createState() => _DaysGridState();
}

class _DaysGridState extends State<_DaysGrid> {
  late DateTime _month = DateTime.utc(widget.source.year, widget.source.month, 1);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;
    final first = _month;
    final daysInMonth = DateRange.month(first).days;
    final offset = first.weekday - 1; // Monday first

    Widget cell(int dayNumber) {
      final d = DateTime.utc(first.year, first.month, dayNumber);
      final isSource = d == dateOnly(widget.source);
      final selected = widget.picked.contains(d);
      // Days that have passed cannot be picked and look disabled.
      final past = d.isBefore(dateOnly(widget.today));
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 1),
        child: Material(
          type: selected || isSource ? MaterialType.canvas : MaterialType.transparency,
          color: selected
              ? scheme.primary
              : isSource
                  ? scheme.surfaceContainerHighest
                  : null,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: isSource || past ? null : () => widget.onToggle(d),
            child: Center(
              child: Text(
                '$dayNumber',
                style: text.bodyMedium?.copyWith(
                  color: selected
                      ? scheme.onPrimary
                      : past
                          ? scheme.outline
                          : isSource
                              ? scheme.onSurfaceVariant
                              : null,
                  fontWeight: selected ? FontWeight.w700 : null,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Seven columns are narrow: the text in them grows only a little.
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: 1.3,
      child: Column(
        children: [
          Row(
            children: [
              IconButton(
                tooltip: S.prevPeriod,
                icon: const Icon(Icons.chevron_left_rounded),
                onPressed: () => setState(() => _month = DateTime.utc(_month.year, _month.month - 1, 1)),
              ),
              Expanded(
                child: Text(rangeTitle(PlanPeriod.month, DateRange.month(first)), textAlign: TextAlign.center, style: text.titleMedium),
              ),
              IconButton(
                tooltip: S.nextPeriod,
                icon: const Icon(Icons.chevron_right_rounded),
                onPressed: () => setState(() => _month = DateTime.utc(_month.year, _month.month + 1, 1)),
              ),
            ],
          ),
          Row(
            children: [
              for (final w in weekdaysShort)
                Expanded(
                  child: Center(
                    child: Text(w, style: text.labelSmall?.copyWith(color: scheme.onSurfaceVariant)),
                  ),
                ),
            ],
          ),
          GridView(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 7,
              mainAxisExtent: Gap.minTouch,
            ),
            padding: EdgeInsets.zero,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: [
              for (var i = 0; i < offset; i++) const SizedBox.shrink(),
              for (var n = 1; n <= daysInMonth; n++) cell(n),
            ],
          ),
        ],
      ),
    );
  }
}
