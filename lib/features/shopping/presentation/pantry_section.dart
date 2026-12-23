import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s6.dart';
import '../../../core/l10n/uk_compare.dart';
import '../../../core/widgets/widgets.dart';
import '../../recipes/data/seed_repository.dart';
import '../data/pantry_provider.dart';
import '../domain/shopping_list.dart';
import 'shopping_amounts.dart';
import 'shopping_rows.dart';

/// Products with a shorter shelf life are not offered as "always at home".
const _minShelfLifeDays = 90;

/// Opens the sheet that says which products are always at home.
Future<void> showPantrySheet(BuildContext context) => showOSheetBuilder<void>(
      context,
      (_) => const _PantrySheet(),
      useRootNavigator: true,
    );

/// The folded block of what the plan needs and is at home already. A tap on a
/// row moves the product to the purchases.
class PantrySection extends ConsumerStatefulWidget {
  const PantrySection({super.key, required this.items});

  final List<ShoppingItem> items;

  @override
  ConsumerState<PantrySection> createState() => _PantrySectionState();
}

class _PantrySectionState extends ConsumerState<PantrySection> {
  bool _open = false;

  Future<void> _buy(ShoppingItem item) async {
    // Taken now: the row is gone after the write.
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(pantryProvider.notifier);
    var saved = false;
    await saveSafely(messenger, () async {
      await notifier.remove(item.ingredientId);
      saved = true;
    });
    if (!saved) return;
    messenger
      ..clearSnackBars()
      ..showSnackBar(SnackBar(
        content: Text(SS6.pantryMoved(item.name)),
        // A snack bar with an action stays by default.
        persist: false,
        action: SnackBarAction(
          label: SS6.restore,
          onPressed: () => saveSafely(messenger, () => notifier.add(item.ingredientId)),
        ),
      ));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final items = [...widget.items]..sort((a, b) => compareUk(a.name, b.name));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FoldHeader(
          key: const ValueKey('pantry_block'),
          title: SS6.pantryBlock(items.length),
          open: _open,
          onTap: () => setState(() => _open = !_open),
        ),
        if (_open) ...[
          for (final item in items)
            Semantics(
              key: ValueKey('pantry_item_${item.ingredientId}_${item.needed.dimension.name}'),
              button: true,
              child: InkWell(
                onTap: () => _buy(item),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: Gap.minTouch),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                    child: Row(
                      children: [
                        Expanded(child: Text(item.name, style: theme.textTheme.bodyLarge)),
                        const SizedBox(width: Gap.md),
                        Text(neededText(item.needed), style: quiet),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              key: const ValueKey('pantry_edit'),
              onPressed: () => showPantrySheet(context),
              child: const Text(SS6.pantryEdit),
            ),
          ),
        ],
      ],
    );
  }
}

/// Every product that keeps long enough, as chips; each tap is saved at once.
class _PantrySheet extends ConsumerWidget {
  const _PantrySheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ingredients = ref.watch(seedDataProvider).value?.ingredients;
    final pantry = ref.watch(pantryIdsProvider);
    final pantryState = ref.watch(pantryProvider);
    final messenger = ScaffoldMessenger.of(context);
    final notifier = ref.read(pantryProvider.notifier);

    final Widget child;
    if (ingredients == null || (!pantryState.hasValue && !pantryState.hasError)) {
      child = const SkeletonList();
    } else {
      final names = <String, String>{
        for (final i in ingredients.values)
          if ((i.shelfLifeDays ?? 0) >= _minShelfLifeDays || pantry.contains(i.id)) i.id: i.name,
        for (final id in pantry)
          if (!ingredients.containsKey(id)) id: id,
      };
      final sorted = names.entries.toList()..sort((a, b) => compareUk(a.value, b.value));
      child = Wrap(
        spacing: Gap.sm,
        children: [
          for (final e in sorted)
            FilterChip(
              key: ValueKey('pantry_chip_${e.key}'),
              label: Text(e.value),
              showCheckmark: true,
              selected: pantry.contains(e.key),
              onSelected: (on) => saveSafely(
                messenger,
                () => on ? notifier.add(e.key) : notifier.remove(e.key),
              ),
            ),
        ],
      );
    }

    return OSheet(title: SS6.pantryTitle, child: child);
  }
}
