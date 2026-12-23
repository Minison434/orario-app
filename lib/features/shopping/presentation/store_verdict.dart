import '../../../core/money/money.dart';
import '../domain/store_options.dart';

/// Every line of the list has an own price at this chain.
bool isCompleteOption(StoreOption o) => o.itemCount > 0 && o.ownItems == o.itemCount;

Set<String> _ids(StoreOption o) => {for (final i in o.list.items) i.ingredientId};

/// How much [chosen] saves against the next cheapest chain, or null when this
/// cannot be said honestly. Only real chains with an own price for every line of
/// the same list are compared, and [chosen] has to be the cheapest of them.
/// The next cheapest chain is the minimum total among the other peers.
Money? storeSaving(List<StoreOption> options, StoreOption chosen) {
  if (chosen.isDemo || !isCompleteOption(chosen)) return null;
  final ids = _ids(chosen);
  final peers = [
    for (final o in options)
      if (!o.isDemo && isCompleteOption(o) && _ids(o).length == ids.length && _ids(o).containsAll(ids)) o,
  ];
  if (peers.length < 2) return null;
  Money? next;
  for (final o in peers) {
    if (o.total.compareTo(chosen.total) < 0) return null;
    if (identical(o, chosen)) continue;
    if (next == null || o.total.compareTo(next) < 0) next = o.total;
  }
  if (next == null) return null;
  return next.compareTo(chosen.total) > 0 ? next - chosen.total : null;
}
