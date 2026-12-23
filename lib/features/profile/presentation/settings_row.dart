import 'package:flutter/material.dart';

import '../../../core/widgets/widgets.dart';

/// A plain row of a settings list: the title on the left, one short value on
/// the right. With a very large font the value goes under the title.
class SettingsRow extends StatelessWidget {
  const SettingsRow({
    super.key,
    required this.title,
    this.value,
    this.onTap,
    this.trailing,
    this.loading = false,
  });

  final String title;
  final String? value;
  final VoidCallback? onTap;

  /// A button after the value.
  final Widget? trailing;

  /// The value is not known yet.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final large = MediaQuery.textScalerOf(context).scale(10) > 15;
    final name = Text(title, style: theme.textTheme.bodyLarge);
    final Widget? current = loading
        ? const Skeleton(width: 80, height: 12)
        : value == null
            ? null
            : Text(
                value!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: large ? TextAlign.start : TextAlign.end,
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
              );

    final Widget words = current == null
        ? name
        : large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [name, const SizedBox(height: Gap.xs), current],
              )
            : LayoutBuilder(
                builder: (context, box) => Row(
                  children: [
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: box.maxWidth * 0.65),
                      child: name,
                    ),
                    const SizedBox(width: Gap.md),
                    Expanded(
                      child: Align(alignment: Alignment.centerRight, child: current),
                    ),
                  ],
                ),
              );

    return MergeSemantics(
      child: Semantics(
        button: onTap != null,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Gap.minTouch),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.sm),
              child: Row(
                children: [
                  Expanded(child: words),
                  if (trailing != null) ...[const SizedBox(width: Gap.sm), trailing!],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
