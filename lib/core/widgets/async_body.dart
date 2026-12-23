import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../l10n/s_common.dart';
import 'empty_state.dart';
import 'error_state.dart';
import 'skeleton.dart';

/// Picks what to show for an [AsyncValue]: skeleton, error, empty or data.
/// Data already there stays on screen while it is being reloaded.
class AsyncBody<T> extends StatelessWidget {
  const AsyncBody({
    super.key,
    required this.value,
    required this.data,
    this.isEmpty,
    this.empty,
    this.skeleton,
    this.onRetry,
  });

  final AsyncValue<T> value;
  final Widget Function(T) data;
  final bool Function(T)? isEmpty;
  final Widget? empty;
  final Widget? skeleton;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    if (value.hasValue) {
      final loaded = value.requireValue;
      if (isEmpty?.call(loaded) ?? false) {
        return empty ?? const EmptyState(title: SCommon.nothingYet);
      }
      return data(loaded);
    }
    // The exception itself is never shown to a person.
    if (value.hasError) return ErrorState(onRetry: onRetry);
    return skeleton ?? const SkeletonList();
  }
}
