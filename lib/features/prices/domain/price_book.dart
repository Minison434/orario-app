import 'price.dart';

/// In-memory set of prices with lookup by ingredient and city.
class PriceBook {
  const PriceBook(this.prices);

  final List<Price> prices;

  /// Cheapest price per unit for [ingredientId] in [cityId]; null if none.
  /// Prices in a different dimension than the first match are ignored.
  Price? cheapest(String ingredientId, String cityId) {
    Price? best;
    for (final p in prices) {
      if (p.ingredientId != ingredientId || p.cityId != cityId) continue;
      if (best == null) {
        best = p;
      } else if (p.packSize.dimension == best.packSize.dimension &&
          p.isCheaperPerUnitThan(best)) {
        best = p;
      }
    }
    return best;
  }
}

/// A price older than this many days is stale; the label says so.
const priceStaleAfterDays = 30;

/// A promotion is shown as "була акція" for this many days after observation.
const promoVisibleForDays = 14;

/// Whole calendar days from [observedAt] to [today] (dates only, no time).
int priceAgeDays(DateTime observedAt, DateTime today) {
  final from = DateTime.utc(observedAt.year, observedAt.month, observedAt.day);
  final to = DateTime.utc(today.year, today.month, today.day);
  return to.difference(from).inDays;
}

/// True if the price is older than [priceStaleAfterDays].
bool isPriceStale(DateTime observedAt, DateTime today) =>
    priceAgeDays(observedAt, today) > priceStaleAfterDays;

/// True if the price has a promotion observed at most [promoVisibleForDays] ago.
bool showPastPromo(Price p, DateTime today) =>
    p.hasPromo && priceAgeDays(p.observedAt, today) <= promoVisibleForDays;
