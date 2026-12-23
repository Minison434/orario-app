import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/s_q1.dart';
import '../../../core/l10n/s_s4.dart';
import '../../../core/l10n/s_s6.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money_format.dart';
import '../../../core/units/quantity_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../stores/data/location_providers.dart';
import '../../preferences/presentation/save_guard.dart';
import '../../stores/domain/store_location.dart';
import '../data/store_providers.dart';
import '../domain/store_options.dart';
import 'store_verdict.dart';
import 'shopping_amounts.dart';

/// Display name of a chain (plain text only, no logos).
String chainName(String chainId) => switch (chainId) {
      'silpo' => SQ1.silpo,
      'fora' => SQ1.fora,
      'novus' => SQ1.novus,
      'atb' => SQ1.atb,
      demoChain => S.demoPricesOption,
      _ => chainId,
    };

int _unpricedCount(StoreOption o) => o.list.items.where((i) => i.price == null).length;

String _nearestText(NearbyStore? nearest) => nearest == null
    ? S.noNearbyStore
    : '${S.nearestStore}: ${nearest.store.address}, ${nearest.store.city} · ${formatDistance(nearest.meters)}';

/// Coverage lines of a chain: own prices, demo fillers, lines without a price.
List<String> _coverage(StoreOption o) => [
      if (!o.isDemo) S.storeCoverage(o.ownItems, o.itemCount),
      if (!o.isDemo && o.demoItems > 0) S.storeDemoItems(o.demoItems),
      if (_unpricedCount(o) > 0) SS6.unpriced(_unpricedCount(o)),
    ];

/// Where to buy: one compact row with the chosen chain and its total; a tap
/// opens the details and the other chains. Choosing a chain sets the prices
/// used everywhere.
class StoreOptionsSection extends ConsumerStatefulWidget {
  const StoreOptionsSection({super.key});

  @override
  ConsumerState<StoreOptionsSection> createState() => _StoreOptionsSectionState();
}

class _StoreOptionsSectionState extends ConsumerState<StoreOptionsSection> {
  /// Everything but the chosen sum is folded away until asked for.
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final options = ref.watch(storeOptionsProvider);
    final selected = ref.watch(selectedStoreOptionProvider);
    if (options.isEmpty || selected == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final quiet = text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final hasPlace = ref.watch(userLocationProvider).value != null;
    final nearest = ref.watch(nearestStoresProvider);
    final saving = storeSaving(options, selected);
    final complete = isCompleteOption(selected);
    final name = selected.isDemo ? SS6.approximateSum : chainName(selected.chainId);
    final String? honest = selected.isDemo
        ? SS6.demoPrices
        : selected.itemCount > 0 && !complete
            ? SS6.incompleteChosen
            : null;

    return OCard(
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            button: true,
            expanded: _open,
            child: InkWell(
              key: const ValueKey('store_row'),
              onTap: () => setState(() => _open = !_open),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Gap.minTouch),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.md),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: Gap.sm,
                              runSpacing: Gap.xs,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text('$name ·', style: text.titleMedium),
                                MoneyText(
                                  selected.total,
                                  size: MoneySize.large,
                                  approximate: !complete || selected.list.hasUnreadLines,
                                ),
                                if (saving != null) PriceTag.text(SS6.cheaperBy(saving.uah)),
                              ],
                            ),
                            if (honest != null) Text(honest, style: quiet),
                          ],
                        ),
                      ),
                      const SizedBox(width: Gap.sm),
                      Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_open) ..._details(context, options, selected, hasPlace, nearest[selected.chainId], quiet),
        ],
      ),
    );
  }

  List<Widget> _details(
    BuildContext context,
    List<StoreOption> options,
    StoreOption chosen,
    bool hasPlace,
    NearbyStore? nearest,
    TextStyle? quiet,
  ) {
    const side = EdgeInsets.symmetric(horizontal: Gap.lg);
    final othersIncomplete = !chosen.isDemo &&
        chosen.itemCount > 0 &&
        isCompleteOption(chosen) &&
        options.any((o) => !o.isDemo && o.chainId != chosen.chainId && !isCompleteOption(o));

    // Without an address the row asks for it. With one it names the nearest
    // store; demo prices have no stores, so only the action is left.
    final String? placeLine = !hasPlace
        ? SS6.enterAddress
        : chosen.isDemo
            ? null
            : _nearestText(nearest);

    return [
      for (final line in [..._coverage(chosen), if (othersIncomplete) SS6.incompleteOthers])
        Padding(padding: side, child: Text(line, style: quiet)),
      Padding(padding: side, child: _PlaceRow(line: placeLine)),
      for (final option in options)
        _StoreRow(
          option: option,
          selected: option.chainId == chosen.chainId,
          best: storeSaving(options, option) != null,
          onSelect: () => trySave(context, () => ref.read(selectedChainProvider.notifier).select(option.chainId)),
        ),
      if (!chosen.isDemo)
        Align(
          alignment: Alignment.centerLeft,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.xs),
            child: TextButton.icon(
              icon: const Icon(Icons.open_in_new_rounded),
              label: const Text(S.openInStore),
              onPressed: () => showOSheetBuilder<void>(
                context,
                (_) => OpenInStoreSheet(option: chosen),
                useRootNavigator: true,
              ),
            ),
          ),
        ),
      Padding(padding: side, child: _IfOneLine(S.whereToBuyHint, style: quiet)),
      const SizedBox(height: Gap.sm),
    ];
  }
}

/// A caption that is shown only when it fits in one line.
class _IfOneLine extends StatelessWidget {
  const _IfOneLine(this.text, {required this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: DefaultTextStyle.of(context).style.merge(style)),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          maxLines: 1,
        )..layout(maxWidth: box.maxWidth);
        final fits = !painter.didExceedMaxLines;
        painter.dispose();
        return fits ? Text(text, style: style, maxLines: 1) : const SizedBox.shrink();
      });
}

/// The address row of the store details: one row, the whole of it opens the
/// address screen.
class _PlaceRow extends StatelessWidget {
  const _PlaceRow({required this.line});

  final String? line;

  @override
  Widget build(BuildContext context) {
    void open() => context.push('/location');
    final line = this.line;

    return Semantics(
      container: true,
      button: true,
      label: line == null ? S.changeAddress : '$line. ${S.changeAddress}',
      onTap: open,
      excludeSemantics: true,
      child: InkWell(
        onTap: open,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Gap.minTouch),
          child: Row(
            children: [
              const Icon(Icons.place_rounded, size: 20),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Text(
                  line ?? S.changeAddress,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall,
                ),
              ),
              const Icon(Icons.chevron_right_rounded),
            ],
          ),
        ),
      ),
    );
  }
}

/// One chain to choose: radio mark, name and total; one short line below only
/// when there is something to say.
class _StoreRow extends StatelessWidget {
  const _StoreRow({
    required this.option,
    required this.selected,
    required this.best,
    required this.onSelect,
  });

  final StoreOption option;
  final bool selected;
  final bool best;
  final VoidCallback onSelect;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final unpriced = _unpricedCount(option);
    final note = [
      if (best) S.cheapestOption,
      if (option.isDemo) SS6.demoPrices,
      if (!option.isDemo && option.demoItems > 0) S.storeDemoItems(option.demoItems),
      if (unpriced > 0) SS6.unpriced(unpriced),
    ].join(' · ');
    final incomplete = !isCompleteOption(option) || option.list.hasUnreadLines;
    final total = incomplete ? SS4.atLeast(option.total.uah) : option.total.uah;

    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onSelect,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Gap.minTouch),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
            child: Row(
              children: [
                Icon(
                  selected ? Icons.radio_button_checked_rounded : Icons.radio_button_unchecked_rounded,
                  color: theme.colorScheme.primary,
                  semanticLabel: selected ? S.chosenStore : null,
                ),
                const SizedBox(width: Gap.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        spacing: Gap.sm,
                        children: [
                          Text(chainName(option.chainId), style: text.bodyLarge),
                          Text(total, style: text.titleSmall),
                        ],
                      ),
                      if (note.isNotEmpty)
                        Text(
                          note,
                          style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Product pages of the chosen store for the planned list, to add them to
/// the store's own cart. Opens plain links; sends no data.
class OpenInStoreSheet extends StatelessWidget {
  const OpenInStoreSheet({super.key, required this.option});

  final StoreOption option;

  /// Plain text of the list: one product per line with amount and page.
  static String listText(StoreOption option) => [
        for (final (i, item) in option.linkedItems.indexed)
          '${i + 1}. ${item.price!.productName ?? item.name}: '
              '${isWeighed(item) ? buyText(item) : S.packsText(item.packs!, formatQuantity(item.price!.packSize))}, '
              '${item.cost!.uah}\n'
              '   ${item.price!.sourceUrl}',
      ].join('\n');

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final items = option.linkedItems;

    return OSheet(
      title: S.storeTitle(chainName(option.chainId)),
      actionBar: ActionBar(
        primaryLabel: S.copyList,
        primaryIcon: Icons.copy_rounded,
        onPrimary: items.isEmpty
            ? null
            : () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: listText(option)));
                messenger.showSnackBar(const SnackBar(content: Text(S.listCopied)));
              },
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(S.openStoreNote, style: text.bodySmall),
          const SizedBox(height: Gap.sm),
          if (items.isEmpty) const Text(S.noLinks),
          for (final item in items)
            // Its own node even when it is the only product.
            MergeSemantics(
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(item.price!.productName ?? item.name),
                subtitle: Text('${S.buy}: ${buyText(item)} · ${item.cost!.uah}'),
                trailing: const Icon(Icons.open_in_new_rounded),
                onTap: () => launchUrl(
                  Uri.parse(item.price!.sourceUrl!),
                  mode: LaunchMode.externalApplication,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
