import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/storage/safe_prefs.dart';
import '../data/planner_providers.dart';
import '../domain/copy_week.dart';
import '../domain/shareable_recipe.dart';

/// Applies [change] to the plan and offers to take it back. Returns false when
/// there was nothing to change or the plan could not be saved.
Future<bool> applyPlanChange(
  BuildContext context,
  WidgetRef ref,
  WeekChange change, {
  required String message,
}) async {
  if (change.isEmpty) return false;
  // Both are taken before any await: the caller may be gone afterwards.
  final messenger = ScaffoldMessenger.of(context);
  final notifier = ref.read(mealPlanProvider.notifier);
  if (!await guardPlanSave(messenger, () => notifier.applyWeekChange(change))) return false;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(message),
      persist: false,
      duration: const Duration(seconds: 6),
      action: SnackBarAction(
        label: SS2.undo,
        onPressed: () => guardPlanSave(messenger, () => notifier.undoWeekChange(change)),
      ),
    ));
  return true;
}

/// Runs a change of the plan and tells the person when it fails. Returns true
/// on success.
Future<bool> guardPlanSave(
  ScaffoldMessengerState messenger,
  Future<void> Function() action,
) async {
  void fail(String message) => messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(content: Text(message)));

  try {
    await action();
    return true;
  } on StorageWriteException {
    fail(SS2.saveFailed);
  } on StateError {
    fail(SS2.saveFailed);
  } on PlanReadOnlyException {
    fail(SS2.saveFailed);
  } on OwnRecipeNotSharedException {
    fail(S.ownRecipeNotShared);
  }
  return false;
}
