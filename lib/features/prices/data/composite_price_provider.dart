import '../domain/price.dart';
import '../domain/price_provider.dart';

/// Real prices where the primary source has them, the fallback (demo)
/// prices for ingredients the primary source does not cover or for cities
/// it does not know. Every price keeps its own source and confidence, so
/// the UI can say which numbers are real and which are demo.
///
/// The primary source may hold several chains (store id `<chain>_<city>`).
/// A demo price is kept for every ingredient that at least one chain lacks,
/// so each chain can still price its whole list (see `pricesOfChain`).
class CompositePriceProvider implements PriceProvider {
  CompositePriceProvider({required this.primary, required this.fallback});

  final PriceProvider primary;
  final PriceProvider fallback;

  @override
  PriceSourceType get sourceType => primary.sourceType;

  @override
  Future<List<Price>> loadPrices(String cityId) async {
    final real = await primary.loadPrices(cityId);
    final byChain = <String, Set<String>>{};
    for (final p in real) {
      byChain.putIfAbsent(p.storeId.split('_').first, () => {}).add(p.ingredientId);
    }
    final demo = await fallback.loadPrices(cityId);
    bool coveredEverywhere(String ingredientId) =>
        byChain.isNotEmpty && byChain.values.every((ids) => ids.contains(ingredientId));
    return [...real, ...demo.where((p) => !coveredEverywhere(p.ingredientId))];
  }
}
