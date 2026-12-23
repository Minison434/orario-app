import 'package:flutter/material.dart';

import '../l10n/s_common.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';
import '../ui/motion.dart';

/// "− 4 +". A button goes pale at its limit.
class QtyStepper extends StatelessWidget {
  const QtyStepper({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 1,
    this.max = 99,
    this.format,
    this.semanticsLabel,
  });

  final int value;
  final ValueChanged<int> onChanged;
  final int min;
  final int max;

  /// How the value is shown, for example "4 порції".
  final String Function(int)? format;

  /// What is being counted, for a screen reader.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final shown = format?.call(value) ?? '$value';

    Widget button(IconData icon, String tooltip, int next, bool enabled) => IconButton(
          onPressed: enabled ? () => onChanged(next) : null,
          tooltip: tooltip,
          iconSize: 24,
          constraints: const BoxConstraints.tightFor(width: Gap.minTouch, height: Gap.minTouch),
          icon: Icon(icon),
        );

    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: semanticsLabel,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: colors.sunken,
          shape: StadiumBorder(side: BorderSide(color: colors.hairline)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            button(Icons.remove_rounded, SCommon.decrease, value - 1, value > min),
            Flexible(
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 32),
                child: Semantics(
                  liveRegion: true,
                  child: SoftSwitcher(
                    valueKey: shown,
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        shown,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium!.copyWith(
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            button(Icons.add_rounded, SCommon.increase, value + 1, value < max),
          ],
        ),
      ),
    );
  }
}
