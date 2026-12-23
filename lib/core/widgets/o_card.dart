import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/app_theme.dart';
import '../theme/tokens.dart';
import '../ui/motion.dart';

enum OCardVariant { raised, sunken, hero }

/// A block of content. [OCardVariant.raised] can be tapped or read as a thing,
/// [OCardVariant.sunken] groups settings, [OCardVariant.hero] is the single
/// dark green card of a screen.
class OCard extends StatefulWidget {
  const OCard({
    super.key,
    required this.child,
    this.variant = OCardVariant.raised,
    this.onTap,
    this.enabled = true,
    this.padding = const EdgeInsets.all(Gap.lg),
  });

  final Widget child;
  final OCardVariant variant;
  final VoidCallback? onTap;

  /// A disabled card is faded and does not react.
  final bool enabled;
  final EdgeInsetsGeometry padding;

  @override
  State<OCard> createState() => _OCardState();
}

class _OCardState extends State<OCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final variant = widget.variant;
    final isDark = theme.brightness == Brightness.dark;
    final tap = widget.enabled ? widget.onTap : null;

    final color = switch (variant) {
      OCardVariant.raised => colors.card,
      OCardVariant.sunken => colors.sunken,
      OCardVariant.hero => colors.hero,
    };
    final radius = BorderRadius.circular(
        variant == OCardVariant.hero ? Radii.hero : Radii.card);

    Widget content = Padding(padding: widget.padding, child: widget.child);
    if (variant == OCardVariant.hero) {
      final hero = AppTheme.onHero(theme);
      content = Theme(
        data: hero,
        child: DefaultTextStyle.merge(
          style: TextStyle(color: colors.onHero),
          child: IconTheme.merge(data: IconThemeData(color: colors.onHero), child: content),
        ),
      );
    }

    Widget card = Material(
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        // No shadows: a hairline is enough to set a card apart.
        side: variant == OCardVariant.raised || (isDark && variant == OCardVariant.sunken)
            ? BorderSide(color: colors.hairline)
            : BorderSide.none,
      ),
      child: tap == null
          ? content
          : InkWell(
              onTap: tap,
              onHighlightChanged: (v) => setState(() => _pressed = v),
              child: content,
            ),
    );
    if (widget.onTap != null) {
      card = Semantics(
        button: true,
        enabled: widget.enabled,
        child: AnimatedScale(
          scale: _pressed && tap != null ? 0.98 : 1,
          duration: motion(context, Dur.press),
          curve: Dur.pressCurve,
          child: card,
        ),
      );
    }
    return widget.enabled ? card : Opacity(opacity: 0.5, child: card);
  }
}
