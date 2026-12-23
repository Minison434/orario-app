import 'package:flutter/material.dart';

import '../../../core/widgets/widgets.dart';

/// The bottom bar of the add screens. Like [ActionBar], but its buttons have keys
/// and the main one can show a spinner; it also stays above the keyboard.
class DraftBar extends StatelessWidget {
  const DraftBar({
    super.key,
    required this.primaryLabel,
    this.onPrimary,
    this.primaryKey,
    this.busy = false,
    this.secondaryLabel,
    this.onSecondary,
    this.secondaryKey,
  });

  final String primaryLabel;

  /// Null disables the main button.
  final VoidCallback? onPrimary;
  final Key? primaryKey;
  final bool busy;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;
  final Key? secondaryKey;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.card,
          boxShadow: Shadows.e2(theme.brightness),
          border: theme.brightness == Brightness.dark ? Border(top: BorderSide(color: colors.hairline)) : null,
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
            child: Center(
              heightFactor: 1,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: Gap.contentMaxWidth),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      key: primaryKey,
                      onPressed: busy ? null : onPrimary,
                      child: busy
                          ? Semantics(
                              label: SCommon.loading,
                              child: const SizedBox.square(
                                dimension: Gap.xl,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            )
                          : Text(primaryLabel, textAlign: TextAlign.center),
                    ),
                    if (secondaryLabel != null) ...[
                      const SizedBox(height: Gap.sm),
                      FilledButton.tonal(
                        key: secondaryKey,
                        onPressed: onSecondary,
                        child: Text(secondaryLabel!, textAlign: TextAlign.center),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
