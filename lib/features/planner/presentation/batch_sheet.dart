import 'package:flutter/material.dart';

import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/domain/storage.dart';
import '../domain/batch_plan.dart';
import 'date_labels.dart';

/// What the person chose in the batch sheet.
class BatchChoice {
  const BatchChoice({required this.portions, required this.days});

  final int portions;
  final int days;
}

/// "Cook once": how many portions to cook and over how many days to eat them.
/// Returns null when the sheet is dismissed (nothing changes).
Future<BatchChoice?> showBatchSheet(
  BuildContext context, {
  required Recipe recipe,
  required DateTime start,
}) =>
    showOSheetBuilder<BatchChoice>(
      context,
      (_) => BatchSheet(recipe: recipe, start: start),
    );

class BatchSheet extends StatefulWidget {
  const BatchSheet({super.key, required this.recipe, required this.start});

  final Recipe recipe;
  final DateTime start;

  @override
  State<BatchSheet> createState() => _BatchSheetState();
}

class _BatchSheetState extends State<BatchSheet> {
  late int _portions = widget.recipe.servings;
  late int _days = _clampDays(maxBatchDays(widget.recipe), widget.recipe.servings);

  int _clampDays(int days, int portions) => days > portions ? portions : days;

  void _setPortions(int v) => setState(() {
        _portions = v;
        _days = _clampDays(_days, v);
      });

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    final maxDays = maxBatchDays(widget.recipe);
    final plan = distributeBatch(start: widget.start, days: _days, portions: _portions);

    Widget stepper(String label, int value, int max, ValueChanged<int> onChanged) => Padding(
          padding: const EdgeInsets.only(bottom: Gap.sm),
          // The stepper goes under its label when they do not fit side by side.
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Gap.md,
            runSpacing: Gap.xs,
            children: [
              Text(label, style: text.bodyLarge),
              QtyStepper(value: value, max: max, onChanged: onChanged, semanticsLabel: label),
            ],
          ),
        );

    return OSheet(
      title: S.batchTitle,
      actionBar: ActionBar(
        primaryLabel: S.batchAdd,
        onPrimary: () => Navigator.of(context).pop(BatchChoice(portions: _portions, days: _days)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(widget.recipe.title, style: text.titleSmall),
          const SizedBox(height: Gap.xs),
          Text(
            S.batchLead(upToDaysText(maxDays)),
            style: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: Gap.md),
          stepper(S.batchPortions, _portions, 30, _setPortions),
          stepper(S.batchDays, _days, _clampDays(maxDays, _portions), (v) => setState(() => _days = v)),
          for (final d in plan)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.xs),
              child: Wrap(
                alignment: WrapAlignment.spaceBetween,
                spacing: Gap.md,
                children: [
                  Text('${weekdayFull(d.date)}, ${dayMonth(d.date)}'),
                  Text(servingsText(d.portions), style: text.titleSmall),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
