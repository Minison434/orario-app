import 'package:flutter/material.dart';

import '../../../core/l10n/s_s9b.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../planner/domain/copy_week.dart';

/// Runs [save]; when the data could not be written, says so in a snack bar.
/// Returns true when it was saved.
Future<bool> trySave(BuildContext context, Future<void> Function() save) async {
  final messenger = ScaffoldMessenger.maybeOf(context);
  try {
    await save();
    return true;
  } on StorageWriteException {
    // Reported below.
  } on StateError {
    // The data is not loaded or not available.
  } on PlanReadOnlyException {
    // Not allowed to change it.
  }
  messenger?.showSnackBar(const SnackBar(content: Text(SS9b.saveFailed)));
  return false;
}
