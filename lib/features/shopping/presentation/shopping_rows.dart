import 'package:flutter/material.dart';

import '../../../core/l10n/s_prices.dart';
import '../../../core/l10n/s_s6.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/money/money_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../prices/domain/price_book.dart';
import '../domain/shopping_list.dart';
import 'shopping_amounts.dart';

/// Runs a write and tells the person when it did not work.
Future<void> saveSafely(ScaffoldMessengerState messenger, Future<void> Function() write) async {
  try {
    await write();
  } catch (_) {
    messenger
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text(SS6.saveFailed)));
  }
}

/// A narrow screen or large text: side content goes under the name.
bool isCompactRow(BuildContext context) =>
    MediaQuery.sizeOf(context).width < 360 || MediaQuery.textScalerOf(context).scale(16) > 20;

const _struck = TextStyle(decoration: TextDecoration.lineThrough);

/// A department of the list: a header that folds the rows. Open at first.
class ShoppingGroup extends StatefulWidget {
  const ShoppingGroup({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  State<ShoppingGroup> createState() => _ShoppingGroupState();
}

class _ShoppingGroupState extends State<ShoppingGroup> {
  bool _open = true;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FoldHeader(
            title: widget.title,
            open: _open,
            onTap: () => setState(() => _open = !_open),
          ),
          if (_open) ...widget.children,
        ],
      );
}

/// A plain header row with a fold mark.
class FoldHeader extends StatelessWidget {
  const FoldHeader({super.key, required this.title, required this.open, required this.onTap});

  final String title;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        expanded: open,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Gap.minTouch),
            child: Row(
              children: [
                Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
                Icon(open ? Icons.expand_less_rounded : Icons.expand_more_rounded),
              ],
            ),
          ),
        ),
      );
}

/// A line of the plan that is still to buy: name, one quiet line and the price.
/// The rest is in a details sheet (tap on the price or long press on the row).
class ShoppingItemTile extends StatelessWidget {
  const ShoppingItemTile({super.key, required this.item, required this.today, required this.onChanged});

  final ShoppingItem item;
  final DateTime today;

  /// Null when marks cannot be changed.
  final VoidCallback? onChanged;

  void _details(BuildContext context) => showOSheetBuilder<void>(
        context,
        (_) => _ItemDetailsSheet(item: item, today: today),
        useRootNavigator: true,
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final compact = isCompactRow(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final line = item.issue == ShoppingIssue.none ? buyText(item) : S.noPriceShort;
    final cost = item.cost == null
        ? null
        : Tooltip(
            message: SS6.details,
            child: InkWell(
              key: ValueKey('details_${item.ingredientId}'),
              onTap: () => _details(context),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minWidth: Gap.minTouch, minHeight: Gap.minTouch),
                child: Align(
                  alignment: compact ? Alignment.centerLeft : Alignment.centerRight,
                  widthFactor: 1,
                  heightFactor: 1,
                  child: Text(item.cost!.uah, style: theme.textTheme.titleSmall),
                ),
              ),
            ),
          );

    return GestureDetector(
      onLongPress: () => _details(context),
      child: CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        controlAffinity: ListTileControlAffinity.leading,
        checkboxShape: const CircleBorder(),
        value: false,
        onChanged: onChanged == null ? null : (_) => onChanged!(),
        title: Text(item.name),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(line, style: quiet),
            if (compact) ?cost,
          ],
        ),
        secondary: compact ? null : cost,
      ),
    );
  }
}

/// What to order, what is needed and what stays afterwards.
class _ItemDetailsSheet extends StatelessWidget {
  const _ItemDetailsSheet({required this.item, required this.today});

  final ShoppingItem item;
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    final price = item.price;
    final needed = '${S.needed} ${neededText(item.needed)}';

    return OSheet(
      title: item.name,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // What you actually order comes first: you cannot buy 50 g of a
          // 100 g pack, so then comes what stays afterwards.
          if (item.issue == ShoppingIssue.none) ...[
            Text('${S.buy}: ${buyText(item)}'),
            Text('$needed · ${S.leftover} ${leftoverText(item.leftover!)}'),
          ] else
            Text('$needed · ${S.noPriceShort}'),
          if (price != null && showPastPromo(price, today))
            Text(SPrices.pastPromo(price.price, price.observedAt)),
        ],
      ),
    );
  }
}

/// The folded block of everything already bought.
class BoughtBlock extends StatefulWidget {
  const BoughtBlock({super.key, required this.rows, this.footer});

  final List<Widget> rows;
  final Widget? footer;

  @override
  State<BoughtBlock> createState() => _BoughtBlockState();
}

class _BoughtBlockState extends State<BoughtBlock> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FoldHeader(
            key: const ValueKey('bought_block'),
            title: SS6.boughtBlock(widget.rows.length),
            open: _open,
            onTap: () => setState(() => _open = !_open),
          ),
          if (_open) ...widget.rows,
          if (_open) ?widget.footer,
        ],
      );
}

/// A bought line: ticked, struck through, with a way back.
class BoughtTile extends StatelessWidget {
  const BoughtTile({super.key, required this.id, required this.title, required this.onRestore, this.onDelete});

  final String id;
  final String title;

  /// Null when marks cannot be changed.
  final VoidCallback? onRestore;

  /// Only hand-added things can be deleted.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final compact = isCompactRow(context);
    final actions = [
      TextButton(key: ValueKey('restore_$id'), onPressed: onRestore, child: const Text(SS6.restore)),
      if (onDelete != null)
        IconButton(tooltip: S.extrasDelete, icon: const Icon(Icons.close_rounded), onPressed: onDelete),
    ];
    final tile = CheckboxListTile(
      contentPadding: EdgeInsets.zero,
      controlAffinity: ListTileControlAffinity.leading,
      checkboxShape: const CircleBorder(),
      value: true,
      onChanged: onRestore == null ? null : (_) => onRestore!(),
      title: Text(title, style: _struck),
      secondary: compact ? null : Row(mainAxisSize: MainAxisSize.min, children: actions),
    );
    if (!compact) return tile;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        tile,
        Wrap(alignment: WrapAlignment.end, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
      ],
    );
  }
}
