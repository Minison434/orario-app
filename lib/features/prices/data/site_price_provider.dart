import '../../recipes/data/seed_parser.dart';
import '../domain/price.dart';
import '../domain/price_provider.dart';

/// Prices collected from public product pages of store sites (source type
/// site_collection), one bundled snapshot per chain. Reads snapshots, so the
/// app stays offline.
class SitePriceProvider implements PriceProvider {
  SitePriceProvider({required Map<SiteChain, String> csvs})
      : _prices = [
          for (final e in csvs.entries) ...parseSitePrices(e.value, e.key),
        ];

  final List<Price> _prices;

  @override
  PriceSourceType get sourceType => PriceSourceType.siteCollection;

  @override
  Future<List<Price>> loadPrices(String cityId) async =>
      _prices.where((p) => p.cityId == cityId).toList();
}
