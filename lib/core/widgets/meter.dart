import 'package:flutter/material.dart';

import '../l10n/s_common.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';
import '../ui/motion.dart';

enum MeterTone { normal, near, over }

/// A bar with a "N з M" label. Green while there is room, yellow from 85%,
/// tomato above the limit.
class Meter extends StatelessWidget {
  const Meter({
    super.key,
    required this.value,
    required this.max,
    required this.label,
    this.overLabel,
    this.title,
  });

  final num value;
  final num max;

  /// "N з M", already formatted.
  final String label;

  /// Text shown above the limit; by default "понад бюджет на N".
  final String Function(num over)? overLabel;
  final String? title;

  static MeterTone toneFor(num value, num max) {
    final limit = max < 0 ? 0 : max;
    if (value > limit) return MeterTone.over;
    if (limit > 0 && value * 100 >= limit * 85) return MeterTone.near;
    return MeterTone.normal;
  }

  static String _number(num n) {
    if (n == n.roundToDouble()) return n.round().toString();
    return n.toStringAsFixed(1).replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);
    final tone = toneFor(value, max);
    final limit = max < 0 ? 0 : max;
    final fraction = limit == 0
        ? (value > 0 ? 1.0 : 0.0)
        : (value / limit).clamp(0.0, 1.0).toDouble();
    final color = switch (tone) {
      MeterTone.normal => scheme.primary,
      MeterTone.near => colors.tag,
      MeterTone.over => scheme.tertiary,
    };
    final over = value - limit;
    final overText = tone != MeterTone.over
        ? null
        : overLabel?.call(over) ?? SCommon.overBy(_number(over));

    Widget labelText = Text(
      label,
      style: text.titleSmall!.copyWith(
        color: tone == MeterTone.near ? colors.onTag : scheme.onSurface,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    if (tone == MeterTone.near) {
      labelText = DecoratedBox(
        decoration: BoxDecoration(
          color: colors.tag,
          borderRadius: BorderRadius.circular(Radii.badge),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: Gap.sm, vertical: 2),
          child: labelText,
        ),
      );
    }

    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Wrap(
            alignment: title == null ? WrapAlignment.start : WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: Gap.md,
            runSpacing: Gap.xs,
            children: [
              if (title != null) Text(title!, style: text.titleSmall),
              labelText,
            ],
          ),
          const SizedBox(height: Gap.sm),
          SizedBox(
            height: 10,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: 0, end: fraction),
              duration: motion(context, Dur.fill),
              curve: Dur.fillCurve,
              builder: (context, v, _) => DecoratedBox(
                decoration: ShapeDecoration(color: colors.highlight, shape: const StadiumBorder()),
                child: FractionallySizedBox(
                  alignment: Alignment.centerLeft,
                  widthFactor: v.clamp(0.0, 1.0),
                  heightFactor: 1,
                  child: v <= 0
                      ? null
                      : DecoratedBox(
                          decoration: ShapeDecoration(
                            color: color,
                            // Yellow alone is too faint on a light track.
                            shape: StadiumBorder(
                              side: tone == MeterTone.near &&
                                      theme.brightness == Brightness.light
                                  ? BorderSide(color: Color.lerp(colors.tag, colors.onTag, 0.45)!)
                                  : BorderSide.none,
                            ),
                          ),
                        ),
                ),
              ),
            ),
          ),
          if (overText != null) ...[
            const SizedBox(height: Gap.xs),
            Text(overText, style: text.titleSmall!.copyWith(color: scheme.tertiary)),
          ],
        ],
      ),
    );
  }
}
