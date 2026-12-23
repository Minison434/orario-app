import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/strings.dart';
import '../data/extra_items_provider.dart';
import 'shopping_rows.dart';

/// "Додатково": things the person adds by hand (bread, soap), still to buy.
/// They are personal, so they stay active in a view-only group.
class ExtraItemsSection extends ConsumerWidget {
  const ExtraItemsSection({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(extraItemsValueProvider);
    final open = items.where((i) => !i.checked).toList();
    if (open.isEmpty) return const SizedBox.shrink();
    final notifier = ref.read(extraItemsProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);

    return ShoppingGroup(
      title: S.extrasTitle,
      children: [
        for (final item in open)
          CheckboxListTile(
            key: ValueKey('extra_${item.id}'),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            checkboxShape: const CircleBorder(),
            value: false,
            onChanged: (_) => saveSafely(messenger, () => notifier.toggle(item.id)),
            title: Text(item.title),
            secondary: IconButton(
              tooltip: S.extrasDelete,
              icon: const Icon(Icons.close_rounded),
              onPressed: () => saveSafely(messenger, () => notifier.remove(item.id)),
            ),
          ),
      ],
    );
  }
}
