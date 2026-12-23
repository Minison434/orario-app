import 'package:flutter/material.dart';

import '../l10n/s_common.dart';
import '../l10n/s_s4.dart';
import '../money/money.dart';
import '../money/money_format.dart';
import '../theme/app_text.dart';
import '../ui/motion.dart';

enum MoneySize {
  /// The main number of a screen.
  hero,

  /// A total inside a block.
  large,

  /// A price in a list row.
  row,
}

/// A sum of money with digits of equal width. A too wide sum is scaled down
/// instead of overflowing.
class MoneyText extends StatelessWidget {
  const MoneyText(
    this.amount, {
    super.key,
    this.size = MoneySize.row,
    this.approximate = false,
    this.color,
    this.textAlign,
  });

  /// Null means there is no price.
  final Money? amount;
  final MoneySize size;

  /// Adds "від" ("at least") when the price is incomplete: the sum is a lower bound.
  final bool approximate;
  final Color? color;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final base = switch (size) {
      MoneySize.hero => AppText.of(context).heroMoney,
      MoneySize.large => theme.textTheme.titleLarge!,
      MoneySize.row => theme.textTheme.titleSmall!,
    };
    final value = amount;
    final text = value == null
        ? SCommon.noPrice
        : (approximate
            ? SS4.atLeast(size == MoneySize.hero ? value.uahShort : value.uah)
            : (size == MoneySize.hero ? value.uahShort : value.uah));
    final style = value == null
        ? theme.textTheme.bodyMedium!.copyWith(color: theme.colorScheme.onSurfaceVariant)
        : base.copyWith(
            color: color ?? theme.colorScheme.onSurface,
            fontFeatures: const [FontFeature.tabularFigures()],
          );
    final alignment = switch (textAlign) {
      TextAlign.center => Alignment.center,
      TextAlign.end || TextAlign.right => Alignment.centerRight,
      _ => Alignment.centerLeft,
    };

    return SoftSwitcher(
      valueKey: text,
      alignment: alignment,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: alignment,
        child: Text(text, style: style, textAlign: textAlign, maxLines: 1, softWrap: false),
      ),
    );
  }
}
