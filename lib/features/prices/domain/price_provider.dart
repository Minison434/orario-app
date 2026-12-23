import 'price.dart';

/// Single entry point for prices. The source (manual CSV, partner API, user
/// submitted, site collection) is chosen by configuration, never by UI code.
abstract interface class PriceProvider {
  /// Which kind of source this provider reads.
  PriceSourceType get sourceType;

  /// All known prices for [cityId].
  Future<List<Price>> loadPrices(String cityId);
}
