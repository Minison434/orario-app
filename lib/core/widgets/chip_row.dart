import 'package:flutter/material.dart';

import '../theme/app_colors.dart';
import '../theme/tokens.dart';

@immutable
class ChipItem<T> {
  const ChipItem({required this.value, required this.label, this.count, this.icon});

  final T value;
  final String label;
  final int? count;
  final IconData? icon;
}

/// A horizontal strip of filter chips. Its height follows the text size.
class ChipRow<T> extends StatelessWidget {
  const ChipRow({
    super.key,
    required this.items,
    required this.selected,
    required this.onTap,
    this.padding = EdgeInsets.zero,
  });

  final List<ChipItem<T>> items;
  final Set<T> selected;
  final ValueChanged<T> onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final colors = AppColors.of(context);

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: padding,
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: Gap.sm),
            _chip(items[i], selected.contains(items[i].value), theme, scheme, colors),
          ],
        ],
      ),
    );
  }

  Widget _chip(
    ChipItem<T> item,
    bool isSelected,
    ThemeData theme,
    ColorScheme scheme,
    AppColors colors,
  ) {
    final ink = isSelected ? scheme.onPrimaryContainer : scheme.onSurface;
    return FilterChip(
      selected: isSelected,
      onSelected: (_) => onTap(item.value),
      showCheckmark: false,
      side: BorderSide(color: isSelected ? scheme.primary : colors.hairline),
      avatar: item.icon == null
          ? null
          : Icon(item.icon, size: 20, color: isSelected ? ink : scheme.onSurfaceVariant),
      label: Text.rich(
        TextSpan(
          text: item.label,
          children: [
            if (item.count != null)
              TextSpan(
                text: '  ${item.count}',
                style: TextStyle(
                  fontWeight: FontWeight.w600,
                  color: isSelected ? ink : scheme.onSurfaceVariant,
                ),
              ),
          ],
        ),
      ),
      labelStyle: theme.textTheme.labelLarge!.copyWith(color: ink),
    );
  }
}
