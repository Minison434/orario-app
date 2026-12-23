import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../features/prices/domain/price.dart';

/// Build flavor selected by the entry point (main_dev.dart / main_prod.dart).
enum Flavor { dev, prod }

class AppConfig {
  const AppConfig({
    required this.flavor,
    this.priceSource = PriceSourceType.manualCsv,
  });

  final Flavor flavor;

  /// Where prices come from. Switch here (or per flavor), never in UI code.
  final PriceSourceType priceSource;

  bool get isDev => flavor == Flavor.dev;

  String get appName => isDev ? 'Orario DEV' : 'Orario';
}

/// Overridden in [bootstrap]; throws if read before that.
final appConfigProvider = Provider<AppConfig>(
  (ref) => throw UnimplementedError('appConfigProvider must be overridden'),
);
