import 'package:flutter/material.dart';

import '../../../core/l10n/strings.dart';

/// Five tappable stars. Tapping the current rating again clears it.
class StarRating extends StatelessWidget {
  const StarRating({super.key, required this.stars, required this.onChanged});

  /// 0 means not rated.
  final int stars;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= 5; i++)
          IconButton(
            tooltip: S.rateTooltip(i),
            // 48 dp touch target for each star
            constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
            onPressed: () => onChanged(i == stars ? 0 : i),
            icon: Icon(
              i <= stars ? Icons.star_rounded : Icons.star_outline_rounded,
              color: i <= stars ? scheme.primary : scheme.onSurfaceVariant,
              size: 28,
            ),
          ),
      ],
    );
  }
}
