import '../../../core/money/money.dart';
import '../../../core/units/quantity.dart';

/// Where a price came from.
enum PriceSourceType { manualCsv, partnerApi, userSubmitted, siteCollection }

/// How much a price can be trusted (ordered from weakest to strongest).
enum Confidence { demo, low, medium, high }

class City {
  const City({required this.id, required this.name});

  final String id;
  final String name;
}

class Store {
  const Store({required this.id, required this.name, required this.cityId});

  final String id;
  final String name;
  final String cityId;
}

/// Price of one pack ([packSize]) of an ingredient in a store and city.
class Price {
  const Price({
    required this.ingredientId,
    required this.storeId,
    required this.cityId,
    required this.price,
    required this.packSize,
    required this.observedAt,
    required this.sourceType,
    required this.sourceRef,
    required this.confidence,
    this.productId,
    this.minPacks = 1,
    this.productName,
    this.sourceUrl,
    this.regularPrice,
  }) : assert(minPacks >= 1);

  /// Name of the store product the price was read from (site collection).
  final String? productName;

  /// Public page of that product.
  final String? sourceUrl;

  /// Price without the current promotion, if different from [price].
  final Money? regularPrice;

  final String ingredientId;
  final String? productId;

  /// Minimum number of packs the store lets you order (for example 2 for
  /// products sold only in pairs). The shopping list never goes below it.
  final int minPacks;
  final String storeId;
  final String cityId;

  /// Price of one whole pack.
  final Money price;
  final Quantity packSize;
  final DateTime observedAt;
  final PriceSourceType sourceType;

  /// Human readable source label, for example "демо" or a store name.
  final String sourceRef;
  final Confidence confidence;

  /// True if a promotion makes [price] lower than [regularPrice].
  bool get hasPromo => regularPrice != null && regularPrice!.kopecks > price.kopecks;

  /// Price the shelf shows: the regular price if there is a promotion,
  /// otherwise [price]. Money totals use it.
  Money get shelfPrice => hasPromo ? regularPrice! : price;

  /// True if this pack is cheaper per unit than [other] (same dimension).
  /// Compares shelf prices.
  bool isCheaperPerUnitThan(Price other) =>
      shelfPrice.kopecks * other.packSize.milli <
      other.shelfPrice.kopecks * packSize.milli;
}
