import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/tokens.dart';

/// The bar stuck to the bottom: one main button and at most one second one.
/// Buttons are stacked when they do not fit side by side.
class ActionBar extends StatelessWidget {
  const ActionBar({
    super.key,
    required this.primaryLabel,
    this.onPrimary,
    this.primaryIcon,
    this.secondaryLabel,
    this.onSecondary,
    this.leading,
  });

  final String primaryLabel;

  /// Null disables the main button.
  final VoidCallback? onPrimary;
  final IconData? primaryIcon;
  final String? secondaryLabel;
  final VoidCallback? onSecondary;

  /// For example a sum or a [QtyStepper].
  final Widget? leading;

  /// Room kept for [leading] when deciding whether the row fits.
  /// Fits a stepper with a unit, like "12 порц.".
  static const _leadingWidth = 176.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final scaler = MediaQuery.textScalerOf(context);

    double textWidth(String value) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: theme.textTheme.labelLarge),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final primary = primaryIcon == null
        ? FilledButton(
            onPressed: onPrimary,
            child: Text(primaryLabel, textAlign: TextAlign.center),
          )
        : FilledButton.icon(
            onPressed: onPrimary,
            icon: Icon(primaryIcon, size: 20),
            label: Text(primaryLabel, textAlign: TextAlign.center),
          );
    final secondary = secondaryLabel == null
        ? null
        : FilledButton.tonal(
            onPressed: onSecondary,
            child: Text(secondaryLabel!, textAlign: TextAlign.center),
          );

    final row = LayoutBuilder(builder: (context, box) {
      var needed = textWidth(primaryLabel) + Gap.x4 + (primaryIcon == null ? 0 : 28);
      if (secondaryLabel != null) needed += textWidth(secondaryLabel!) + Gap.x4 + Gap.sm;
      if (leading != null) needed += _leadingWidth + Gap.md;

      if (needed <= box.maxWidth) {
        return Row(
          children: [
            if (leading != null) ...[
              // Its natural width, so the main button takes all the rest.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: box.maxWidth / 2),
                child: leading,
              ),
              const SizedBox(width: Gap.md),
            ],
            if (secondary != null) ...[secondary, const SizedBox(width: Gap.sm)],
            Expanded(child: primary),
          ],
        );
      }
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (leading != null) ...[Center(child: leading!), const SizedBox(height: Gap.sm)],
          primary,
          if (secondary != null) ...[const SizedBox(height: Gap.sm), secondary],
        ],
      );
    });

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        boxShadow: Shadows.e2(theme.brightness),
        border: theme.brightness == Brightness.dark
            ? Border(top: BorderSide(color: colors.hairline))
            : null,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: Gap.contentMaxWidth),
              child: row,
            ),
          ),
        ),
      ),
    );
  }
}
