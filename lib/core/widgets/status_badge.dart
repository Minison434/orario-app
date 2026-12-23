import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/tokens.dart';

enum BadgeTone { neutral, green, tomato, tag }

/// A short mark: "свій", "демо", "з сайту".
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.text, {super.key, this.tone = BadgeTone.neutral});

  final String text;
  final BadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final (background, ink) = switch (tone) {
      BadgeTone.neutral => (colors.highlight, scheme.onSurfaceVariant),
      BadgeTone.green => (scheme.primaryContainer, scheme.onPrimaryContainer),
      BadgeTone.tomato => (scheme.tertiaryContainer, scheme.onTertiaryContainer),
      BadgeTone.tag => (colors.tag, colors.onTag),
    };
    return DecoratedBox(
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(Radii.badge),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: Gap.xs),
        child: Text(text, style: theme.textTheme.labelMedium!.copyWith(color: ink)),
      ),
    );
  }
}
