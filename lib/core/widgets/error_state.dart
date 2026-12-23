import 'package:flutter/material.dart';

import '../l10n/s_common.dart';
import 'empty_state.dart';

/// Something failed: an icon, a human phrase and "Спробувати ще".
class ErrorState extends StatelessWidget {
  const ErrorState({super.key, this.message, this.onRetry});

  /// Text for a person; never put an exception here.
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => EmptyState(
        icon: Icons.error_outline_rounded,
        title: message ?? SCommon.somethingWrong,
        actionLabel: onRetry == null ? null : SCommon.retry,
        onAction: onRetry,
      );
}
