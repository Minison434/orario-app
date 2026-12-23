import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s9b.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../preferences/presentation/save_guard.dart';
import '../data/nutrition_providers.dart';

/// Asks for the daily calorie goal and saves it. Returns when done.
Future<void> editCalorieGoal(BuildContext context, WidgetRef ref) async {
  final current = ref.read(calorieGoalProvider).value ?? defaultCalorieGoal;
  await showDialog<void>(
    context: context,
    builder: (dialog) => _GoalDialog(
      initial: current,
      onSave: (v) => trySave(dialog, () => ref.read(calorieGoalProvider.notifier).set(v)),
    ),
  );
}

/// Parses "2000" or "2 000"; null for anything outside the allowed range.
int? parseCalorieGoal(String input) {
  final text = input.trim().replaceAll(RegExp(r'\s'), '');
  if (!RegExp(r'^\d{3,4}$').hasMatch(text)) return null;
  final v = int.parse(text);
  return (v >= minCalorieGoal && v <= maxCalorieGoal) ? v : null;
}

class _GoalDialog extends StatefulWidget {
  const _GoalDialog({required this.initial, required this.onSave});

  final int initial;

  /// The dialog closes only when this returned true.
  final Future<bool> Function(int) onSave;

  @override
  State<_GoalDialog> createState() => _GoalDialogState();
}

class _GoalDialogState extends State<_GoalDialog> {
  late final TextEditingController _controller =
      TextEditingController(text: '${widget.initial}');
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool _saving = false;

  Future<void> _submit() async {
    if (_saving) return;
    final v = parseCalorieGoal(_controller.text);
    if (v == null) {
      setState(() => _error = S.kcalGoalInvalid);
      return;
    }
    _saving = true;
    final saved = await widget.onSave(v);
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
    final small = Theme.of(context).textTheme.bodySmall;
    return AlertDialog(
      scrollable: true,
      title: const Text(S.kcalGoal),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              hintText: S.kcalGoalHint,
              suffixText: S.kcal,
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          const SizedBox(height: Gap.md),
          Text(S.kcalDisclaimer, style: small),
          const SizedBox(height: Gap.sm),
          Text(SS9b.goalAdultsOnly, style: small),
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
