import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/s_s9b.dart';
import '../../../core/money/money.dart';
import '../../../core/money/money_format.dart';
import '../../../core/widgets/widgets.dart';

/// One past week: what the plan would cost against the budget.
@immutable
class BudgetWeek {
  const BudgetWeek({
    required this.start,
    required this.end,
    required this.plan,
    required this.budget,
    this.incomplete = false,
  });

  final DateTime start;
  final DateTime end;
  final Money plan;
  final Money budget;

  /// Some prices were unknown, so [plan] is a lower bound.
  final bool incomplete;

  bool get isOver => plan.kopecks > budget.kopecks;
}

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';

const _barsHeight = 112.0;

/// Past weeks as pairs of bars (plan filled, budget as an outline), the oldest
/// on the left, with what each plan would cost written below. The budget and
/// the excess are shown by the bars and the icon, and spoken in full.
class BudgetHistory extends StatelessWidget {
  const BudgetHistory({super.key, required this.weeks});

  final List<BudgetWeek> weeks;

  String _spoken(BudgetWeek w) => [
        SS9b.weekSpoken(_date(w.start), _date(w.end), w.plan.uahShort, w.budget.uahShort),
        if (w.isOver) SS9b.overBy((w.plan - w.budget).uahShort),
        if (w.incomplete) SS9b.incomplete,
      ].join(', ');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final text = theme.textTheme;
    final muted = text.bodySmall!.copyWith(color: scheme.onSurfaceVariant);

    if (weeks.every((w) => w.plan.kopecks == 0)) {
      return Text(SS9b.historyEmpty, style: text.bodyMedium);
    }

    final top = weeks.fold<int>(
      1,
      (m, w) => math.max(m, math.max(w.plan.kopecks, w.budget.kopecks)),
    );

    Widget bar(Money value, BoxDecoration decoration) => Container(
          width: 16,
          height: math.max(2, _barsHeight * value.kopecks / top),
          decoration: decoration,
        );
    const corners = BorderRadius.vertical(top: Radius.circular(Gap.xs));
    BoxDecoration filled(Color color) => BoxDecoration(color: color, borderRadius: corners);
    final outlined = BoxDecoration(
      border: Border.all(color: scheme.outline, width: 2),
    );

    Widget legend(BoxDecoration decoration, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(width: 12, height: 12, decoration: decoration),
            const SizedBox(width: Gap.xs),
            Flexible(child: Text(label, style: muted)),
          ],
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final w in weeks)
                Expanded(
                  child: Semantics(
                    container: true,
                    label: _spoken(w),
                    excludeSemantics: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (w.isOver)
                          Icon(Icons.warning_amber_rounded, size: 20, color: scheme.tertiary),
                        const SizedBox(height: Gap.xs),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            bar(w.plan, filled(w.isOver ? scheme.tertiary : scheme.primary)),
                            const SizedBox(width: Gap.xs),
                            bar(w.budget, outlined),
                          ],
                        ),
                        const SizedBox(height: Gap.xs),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(_date(w.start), style: muted, maxLines: 1),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: Gap.md),
          ExcludeSemantics(
            child: Wrap(
              spacing: Gap.lg,
              runSpacing: Gap.xs,
              children: [
                legend(filled(scheme.primary), SS9b.legendPlan),
                legend(outlined, SS9b.legendBudget),
              ],
            ),
          ),
          const SizedBox(height: Gap.lg),
          ExcludeSemantics(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final w in weeks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: Gap.sm),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: Gap.md,
                      children: [
                        Text(
                          '${_date(w.start)}–${_date(w.end)}'
                          '${w.incomplete ? ' · ${SS9b.incomplete}' : ''}',
                          style: text.bodyMedium,
                        ),
                        Text(w.plan.uahShort, style: text.titleSmall),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          Text(SS9b.historyNote, style: muted),
      ],
    );
  }
}
