import '../../recipes/data/seed_parser.dart';
import '../domain/price.dart';
import '../domain/price_provider.dart';
import 'composite_price_provider.dart';
import 'demo_price_provider.dart';
import 'site_price_provider.dart';

/// Creates the price source selected in the app config.
/// - manualCsv: bundled demo prices only.
/// - siteCollection: the bundled snapshots read from product pages of store
///   sites (one per chain), with demo prices as a fallback for ingredients
///   and cities they lack.
/// Partner API and user-submitted sources plug in here later; they fail
/// loudly until they exist.
PriceProvider createPriceProvider(
  PriceSourceType type, {
  required String demoCsv,
  required DateTime observedAt,
  Map<SiteChain, String>? siteCsvs,
}) {
  final demo = DemoPriceProvider(csv: demoCsv, observedAt: observedAt);
  return switch (type) {
    PriceSourceType.manualCsv => demo,
    PriceSourceType.siteCollection => siteCsvs == null || siteCsvs.isEmpty
        ? throw ArgumentError('siteCsvs is required for site_collection')
        : CompositePriceProvider(
            primary: SitePriceProvider(csvs: siteCsvs),
            fallback: demo,
          ),
    PriceSourceType.partnerApi ||
    PriceSourceType.userSubmitted =>
      throw UnsupportedError('Price source "${type.name}" is not available yet'),
  };
}
