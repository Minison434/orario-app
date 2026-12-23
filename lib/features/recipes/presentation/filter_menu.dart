import 'package:flutter/material.dart';

import '../../../core/theme/tokens.dart';

/// A compact dropdown that shows the current choice and opens a menu of
/// options (the selected one is ticked). Replaces rows of filter chips.
class FilterMenu<T> extends StatelessWidget {
  const FilterMenu({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.value,
    required this.label,
    required this.items,
    required this.onSelected,
  });

  final IconData icon;

  /// Accessible name of the menu, for example "Sortuvannya".
  final String tooltip;
  final T value;

  /// Text of the current choice, shown on the button.
  final String label;

  /// Options in order: value and its menu text.
  final Map<T, String> items;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final text = Theme.of(context).textTheme;

    return PopupMenuButton<T>(
      tooltip: tooltip,
      initialValue: value,
      onSelected: onSelected,
      position: PopupMenuPosition.under,
      itemBuilder: (context) => [
        for (final entry in items.entries)
          PopupMenuItem<T>(
            value: entry.key,
            child: Row(
              children: [
                SizedBox(
                  width: 28,
                  child: entry.key == value
                      ? Icon(Icons.check_rounded, size: 20, color: scheme.primary)
                      : null,
                ),
                Flexible(child: Text(entry.value)),
              ],
            ),
          ),
      ],
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: Gap.md),
        decoration: BoxDecoration(
          color: scheme.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(24),
        ),
        child: Row(
          children: [
            Icon(icon, size: 20, color: scheme.primary),
            const SizedBox(width: Gap.sm),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: text.labelLarge,
              ),
            ),
            const Icon(Icons.arrow_drop_down_rounded),
          ],
        ),
      ),
    );
  }
}
