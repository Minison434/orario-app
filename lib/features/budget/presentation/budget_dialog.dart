import 'package:flutter/material.dart';

import '../../../core/l10n/s_s9b.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money_format.dart';
import '../../../core/money/money_parse.dart';
import '../../../core/widgets/widgets.dart';
import '../../planner/domain/meal_plan.dart';
import '../domain/budget_plan.dart';

String periodTitle(PlanPeriod p) => switch (p) {
      PlanPeriod.day => S.periodDay,
      PlanPeriod.week => S.periodWeek,
      PlanPeriod.month => S.periodMonth,
    };

/// Amount and the period it is for; shows what the other periods become.
/// Closes only after [onSave] returned true, so nothing typed is lost.
/// For an existing budget it can also pop `true`: the caller should remove it.
class BudgetDialog extends StatefulWidget {
  const BudgetDialog({super.key, this.initial, required this.anchor, required this.onSave});

  final BudgetSetting? initial;
  final DateTime anchor;
  final Future<bool> Function(BudgetSetting) onSave;

  @override
  State<BudgetDialog> createState() => _BudgetDialogState();
}

class _BudgetDialogState extends State<BudgetDialog> {
  late final TextEditingController _controller;
  late PlanPeriod _period;
  String? _error;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final amount = widget.initial?.amount;
    _period = widget.initial?.period ?? PlanPeriod.week;
    _controller = TextEditingController(
      text: amount == null
          ? ''
          : formatUah(amount, withKopecks: amount.kopecks % 100 != 0, withCurrency: false),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_saving) return;
    final money = parseUah(_controller.text);
    if (money == null) {
      setState(() => _error = S.budgetInvalid);
      return;
    }
    _saving = true;
    final saved = await widget.onSave(BudgetSetting(period: _period, amount: money));
    _saving = false;
    if (!mounted) return;
    if (saved) {
      Navigator.of(context).pop();
    } else {
      setState(() => _error = SS9b.saveFailed);
    }
  }

  @override
  Widget build(BuildContext context) {
    final money = parseUah(_controller.text);
    final preview = money == null
        ? null
        : deriveBudgets(BudgetSetting(period: _period, amount: money), widget.anchor);
    final text = Theme.of(context).textTheme;

    return AlertDialog(
      scrollable: true,
      title: const Text(S.budgetLimit),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              hintText: S.budgetHint,
              suffixText: SS9b.currency,
              errorText: _error,
            ),
            onChanged: (_) => setState(() => _error = null),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: Gap.lg),
          Text(S.budgetPeriodLabel, style: text.titleSmall),
          const SizedBox(height: Gap.sm),
          Wrap(
            spacing: Gap.sm,
            runSpacing: Gap.xs,
            children: [
              for (final p in PlanPeriod.values)
                ChoiceChip(
                  label: Text(periodTitle(p)),
                  showCheckmark: true,
                  selected: _period == p,
                  onSelected: (_) => setState(() => _period = p),
                ),
            ],
          ),
          if (preview != null) ...[
            const SizedBox(height: Gap.md),
            Text(
              '${S.periodDay}: ${preview.day.uahShort}\n'
              '${S.periodWeek}: ${preview.week.uahShort}\n'
              '${S.periodMonth}: ${preview.month.uahShort}',
              style: text.bodySmall,
            ),
          ],
          if (widget.initial != null) ...[
            const SizedBox(height: Gap.md),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: Theme.of(context).colorScheme.error),
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text(SS9b.removeBudgetAction),
            ),
          ],
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(S.cancel),
        ),
        FilledButton(onPressed: _submit, child: const Text(S.save)),
      ],
    );
  }
}
