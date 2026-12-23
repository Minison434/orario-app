import '../../recipes/data/seed_parser.dart';
import '../domain/price.dart';
import '../domain/price_provider.dart';

/// Reads prices from the bundled demo CSV (source type: manual_csv).
/// Takes the CSV text so it can be tested without Flutter assets.
class DemoPriceProvider implements PriceProvider {
  DemoPriceProvider({required String csv, required DateTime observedAt})
      : _prices = parseDemoPrices(csv, observedAt: observedAt);

  final List<Price> _prices;

  @override
  PriceSourceType get sourceType => PriceSourceType.manualCsv;

  @override
  Future<List<Price>> loadPrices(String cityId) async =>
      _prices.where((p) => p.cityId == cityId).toList();
}
