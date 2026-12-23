import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_s6.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../family_group/data/data_scope.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/domain/batch_plan.dart';
import '../../planner/presentation/date_labels.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recommendations/presentation/leftover_suggestions.dart';
import '../data/extra_items_provider.dart';
import '../data/shopping_period.dart';
import '../data/shopping_providers.dart';
import '../data/text_sharer.dart';
import '../domain/extra_items.dart';
import '../domain/shopping_list.dart';
import 'extra_items_section.dart';
import 'pantry_section.dart';
import 'quick_add.dart';
import 'shopping_receipt.dart';
import 'shopping_rows.dart';
import 'shopping_text.dart';
import 'store_options_section.dart';
import '../../../core/l10n/uk_compare.dart';

String aisleLabel(Aisle a) => switch (a) {
      Aisle.produce => S.aisleProduce,
      Aisle.dairy => S.aisleDairy,
      Aisle.meat => S.aisleMeat,
      Aisle.grocery => S.aisleGrocery,
      Aisle.bakery => S.aisleBakery,
      Aisle.frozen => S.aisleFrozen,
      Aisle.other => S.aisleOther,
    };

String _periodLabel(ShoppingPeriod p) => switch (p) {
      ShoppingPeriod.today => SS6.periodToday,
      ShoppingPeriod.week => SS6.periodWeek,
      ShoppingPeriod.nextWeek => SS6.periodNextWeek,
      ShoppingPeriod.month => SS6.periodMonth,
    };

class ShoppingScreen extends ConsumerWidget {
  const ShoppingScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(shoppingListProvider);
    final period = ref.watch(shoppingPeriodProvider);
    final range = ref.watch(shoppingRangeProvider);
    final plan = ref.watch(mealPlanProvider);
    final seed = ref.watch(seedDataProvider);
    final checked = ref.watch(checkedItemsProvider).value ?? const <String>{};
    final extras = ref.watch(extraItemsValueProvider);
    final failed = plan.hasError || seed.hasError;

    // The progress is a number in the subtitle.
    var subtitle = rangeTitle(period.planPeriod, range);
    if (!failed && list != null) {
      final total = list.items.length + extras.length;
      final done = list.items.where((i) => isBought(checked, range, i)).length +
          extras.where((e) => e.checked).length;
      if (total > 0) subtitle = '$subtitle · ${S.boughtOf(done, total)}';
    }

    return OPage(
      title: S.shopping,
      subtitle: subtitle,
      actions: [
        if (list != null && (list.items.isNotEmpty || extras.isNotEmpty))
          IconButton(
            key: const ValueKey('share_list'),
            tooltip: S.shoppingShare,
            icon: const Icon(Icons.ios_share_rounded),
            onPressed: () => _share(context, ref, list, range, period, checked),
          ),
      ],
      children: [
        if (failed)
          ErrorState(
            onRetry: () {
              if (ref.read(baseSeedProvider).hasError) ref.invalidate(baseSeedProvider);
              ref
                ..invalidate(mealPlanProvider)
                ..invalidate(seedDataProvider)
                ..invalidate(checkedItemsProvider);
            },
          )
        else if (list == null)
          const SkeletonList()
        else
          // One child, so that fold states and typed text survive scrolling.
          _ListBody(list: list, range: range, period: period),
      ],
    );
  }
}

/// Sends what is still to buy to another app (or copies it).
Future<void> _share(
  BuildContext context,
  WidgetRef ref,
  ShoppingList list,
  DateRange range,
  ShoppingPeriod period,
  Set<String> checked,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final text = shoppingListText(
    list: list,
    range: range,
    checked: checked,
    title: S.shoppingShareTitle(rangeTitle(period.planPeriod, range)),
    extras: [for (final i in ref.read(extraItemsValueProvider)) if (!i.checked) i.title],
  );
  messenger.clearSnackBars();
  if (text == null) {
    messenger.showSnackBar(const SnackBar(content: Text(S.shoppingShareNothing)));
    return;
  }
  final opened = await ref.read(textSharerProvider).share(text);
  if (!opened) messenger.showSnackBar(const SnackBar(content: Text(S.shoppingShareCopied)));
}

class _ListBody extends ConsumerWidget {
  const _ListBody({required this.list, required this.range, required this.period});

  final ShoppingList list;
  final DateRange range;
  final ShoppingPeriod period;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final note = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final messenger = ScaffoldMessenger.of(context);
    final today = ref.watch(todayProvider);
    final marks = ref.watch(checkedItemsProvider);
    final checked = marks.value ?? const <String>{};
    final extras = ref.watch(extraItemsValueProvider);
    final canMark = ref.watch(canMarkPurchasedProvider);
    final marksReady = marks.hasValue && !marks.hasError;
    final enabled = canMark && marksReady;
    final marker = ref.read(checkedItemsProvider.notifier);
    final extraNotifier = ref.read(extraItemsProvider.notifier);

    // Old marks (without quantity) become the new format once, after this frame.
    if (enabled && list.items.any((i) => checked.contains(legacyItemKey(range, i)))) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        saveSafely(messenger, () => marker.upgradeLegacy(range, list.items));
      });
    }

    void mark(ShoppingItem item, bool bought) =>
        saveSafely(messenger, () => marker.setBought(range, item, bought));

    final hasPlan = list.items.isNotEmpty || list.atHome.isNotEmpty;
    // Days of the period are planned, but all of it was cooked earlier in a batch.
    final plan = ref.watch(mealPlanProvider).value;
    final batchCovered = !hasPlan &&
        plan != null &&
        plan.entriesIn(range).isNotEmpty &&
        entriesBoughtIn(plan, range).isEmpty;
    final boughtItems = [for (final i in list.items) if (isBought(checked, range, i)) i]
      ..sort((a, b) => compareUk(a.name, b.name));
    final boughtExtras = <ExtraItem>[for (final i in extras) if (i.checked) i];
    final total = list.items.length + extras.length;
    final done = boughtItems.length + boughtExtras.length;
    final rangeKey = '${range.start}${range.end}';

    final blocks = <Widget>[
      SingleChildScrollView(
        key: const ValueKey('periods'),
        scrollDirection: Axis.horizontal,
        child: Row(
          spacing: Gap.xs,
          children: [
            for (final p in ShoppingPeriod.values)
              Builder(
                builder: (chip) => ChoiceChip(
                  key: ValueKey('shop_period_${p.name}'),
                  label: Text(_periodLabel(p)),
                  showCheckmark: false,
                  labelPadding: EdgeInsets.zero,
                  selected: period == p,
                  onSelected: (_) {
                    ref.read(shoppingPeriodProvider.notifier).select(p);
                    // With large text the row is wider than the screen: show the chosen chip whole.
                    Scrollable.of(chip).position.ensureVisible(chip.findRenderObject()!, alignment: 0.5);
                  },
                ),
              ),
          ],
        ),
      ),
      if (list.items.isNotEmpty) const StoreOptionsSection(key: ValueKey('stores')),
      if (hasPlan && !canMark) Text(S.viewOnlyList, key: const ValueKey('view_only'), style: note),
      if (marks.hasError)
        Wrap(
          key: const ValueKey('marks_failed'),
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Gap.sm,
          children: [
            Text(SS6.marksFailed, style: note),
            TextButton(
              onPressed: () => ref.invalidate(checkedItemsProvider),
              child: const Text(SCommon.retry),
            ),
          ],
        ),
      if (hasPlan && period == ShoppingPeriod.month)
        Text(S.monthListNote, key: const ValueKey('month_note'), style: note),
      const QuickAddField(key: ValueKey('quick_add_block')),
      if (batchCovered)
        Text(SS6.batchCovered, key: const ValueKey('batch_covered'), style: note)
      else if (!hasPlan && extras.isEmpty) ...[
        EmptyState(
          key: const ValueKey('empty'),
          icon: Icons.shopping_basket_rounded,
          title: SS6.planEmptyTitle,
          actionLabel: S.goToPlan,
          onAction: () => context.go('/planner'),
        ),
      ],
      if (!hasPlan && !batchCovered && extras.isNotEmpty)
        OCard(
          key: const ValueKey('no_plan'),
          variant: OCardVariant.sunken,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(SS6.planEmptyTitle, style: theme.textTheme.titleSmall),
              TextButton(onPressed: () => context.go('/planner'), child: const Text(S.goToPlan)),
            ],
          ),
        ),
      if (total > 0 && done == total)
        Row(
          key: const ValueKey('all_bought'),
          children: [
            Icon(Icons.check_circle_rounded, color: theme.colorScheme.primary),
            const SizedBox(width: Gap.md),
            Expanded(child: Text(SS6.allBought, style: theme.textTheme.titleMedium)),
          ],
        ),
      for (final entry in list.byAisle.entries)
        if (entry.value.any((i) => !isBought(checked, range, i)))
          ShoppingGroup(
            // A new period or a department that appears starts open again.
            key: ValueKey('$rangeKey${entry.key.name}'),
            title: aisleLabel(entry.key),
            children: [
              for (final item in entry.value)
                if (!isBought(checked, range, item))
                  ShoppingItemTile(
                    key: ValueKey('item_${item.ingredientId}_${item.needed.dimension.name}'),
                    item: item,
                    today: today,
                    onChanged: enabled ? () => mark(item, true) : null,
                  ),
            ],
          ),
      if (boughtExtras.length < extras.length) const ExtraItemsSection(key: ValueKey('extras')),
      if (done > 0)
        BoughtBlock(
          key: ValueKey('bought$rangeKey'),
          rows: [
            for (final item in boughtItems)
              BoughtTile(
                key: ValueKey('bought_${item.ingredientId}_${item.needed.dimension.name}'),
                id: item.ingredientId,
                title: item.name,
                onRestore: enabled ? () => mark(item, false) : null,
              ),
            for (final extra in boughtExtras)
              BoughtTile(
                key: ValueKey('bought_extra_${extra.id}'),
                id: extra.id,
                title: extra.title,
                onRestore: () => saveSafely(messenger, () => extraNotifier.toggle(extra.id)),
                onDelete: () => saveSafely(messenger, () => extraNotifier.remove(extra.id)),
              ),
          ],
          footer: boughtExtras.isEmpty
              ? null
              : Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: () => saveSafely(messenger, extraNotifier.clearChecked),
                    child: const Text(S.extrasClearBought),
                  ),
                ),
        ),
      if (list.atHome.isNotEmpty) PantrySection(key: ValueKey('pantry$rangeKey'), items: list.atHome),
      if (hasPlan) const LeftoverSuggestions(key: ValueKey('leftovers')),
      if (hasPlan)
        ShoppingReceipt(
          key: const ValueKey('receipt'),
          range: range,
          period: period,
          hasExtras: boughtExtras.length < extras.length,
        ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      // Every block is keyed; the gap goes inside so that keys stay on the
      // direct children of the column.
      children: [
        for (final block in blocks)
          Padding(key: block.key, padding: const EdgeInsets.only(bottom: Gap.xl), child: block),
      ],
    );
  }
}
