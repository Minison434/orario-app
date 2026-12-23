import 'package:flutter/material.dart';

import '../../../../core/l10n/s_s3.dart';
import '../../../../core/widgets/widgets.dart';

/// The line of quick filters and the button of the others. All of them combine with "and".
class QuickChips extends StatelessWidget {
  const QuickChips({
    super.key,
    required this.savedCount,
    required this.savedOnly,
    required this.quickTime,
    required this.quickPrice,
    required this.moreCount,
    required this.onSavedOnly,
    required this.onQuickTime,
    required this.onQuickPrice,
    required this.onMore,
  });

  final int savedCount;
  final bool savedOnly;
  final bool quickTime;
  final bool quickPrice;

  /// How many filters of the sheet are on.
  final int moreCount;

  final ValueChanged<bool> onSavedOnly;
  final ValueChanged<bool> onQuickTime;
  final ValueChanged<bool> onQuickPrice;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);

    Widget chip(String key, String label, bool selected, ValueChanged<bool> onSelected) {
      final ink = selected ? scheme.onPrimaryContainer : scheme.onSurface;
      return FilterChip(
        key: ValueKey(key),
        selected: selected,
        onSelected: onSelected,
        showCheckmark: false,
        // Narrower than usual, so that all four stand in one line on a phone.
        visualDensity: const VisualDensity(horizontal: VisualDensity.minimumDensity),
        padding: const EdgeInsets.all(Gap.xs / 2),
        labelPadding: const EdgeInsets.symmetric(horizontal: Gap.sm),
        side: BorderSide(color: selected ? scheme.primary : colors.hairline),
        label: Text(label),
        labelStyle: theme.textTheme.labelMedium!.copyWith(color: ink),
      );
    }

    final chips = [
      chip('only_saved', SS3.queue(savedCount), savedOnly, onSavedOnly),
      chip('quick_time', SS3.quickTime, quickTime, onQuickTime),
      chip('quick_price', SS3.quickPrice, quickPrice, onQuickPrice),
      chip(
        'quick_more',
        moreCount == 0 ? SS3.filters : SS3.filtersOn(moreCount),
        moreCount > 0,
        (_) => onMore(),
      ),
    ];

    // Wraps instead of scrolling: no chip is ever off the screen.
    return Wrap(spacing: Gap.xs, children: chips);
  }
}
