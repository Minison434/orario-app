import 'dart:math' as math;

/// A point on the Earth in degrees.
class GeoPoint {
  const GeoPoint(this.lat, this.lon)
      : assert(lat >= -90 && lat <= 90),
        assert(lon >= -180 && lon <= 180);

  final double lat;
  final double lon;

  @override
  bool operator ==(Object other) =>
      other is GeoPoint && other.lat == lat && other.lon == lon;

  @override
  int get hashCode => Object.hash(lat, lon);
}

/// Rough bounds of Ukraine, to catch wrong or swapped coordinates.
bool isInUkraine(GeoPoint p) =>
    p.lat >= 44.0 && p.lat <= 53.0 && p.lon >= 22.0 && p.lon <= 41.0;

/// A physical store of a chain.
class Store {
  const Store({
    required this.id,
    required this.chain,
    required this.city,
    required this.address,
    required this.point,
    this.approximate = false,
  });

  /// Unique id, for example `silpo_kyiv_001`.
  final String id;

  /// Chain id, the same as in price store ids (`silpo`).
  final String chain;

  /// City name for display, for example "Київ".
  final String city;

  /// Street and house, without the city.
  final String address;
  final GeoPoint point;

  /// True when the coordinate is only about 50 m close to the real door.
  final bool approximate;
}

/// A store with its distance from the user.
class NearbyStore {
  const NearbyStore(this.store, this.meters);

  final Store store;
  final double meters;
}

const _earthRadiusMeters = 6371008.8;

/// Great-circle distance in metres (haversine formula).
double distanceMeters(GeoPoint a, GeoPoint b) {
  double rad(double d) => d * math.pi / 180;
  final dLat = rad(b.lat - a.lat);
  final dLon = rad(b.lon - a.lon);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(rad(a.lat)) * math.cos(rad(b.lat)) * math.pow(math.sin(dLon / 2), 2);
  return 2 * _earthRadiusMeters * math.asin(math.min(1.0, math.sqrt(h)));
}

/// The [limit] stores closest to [from], nearest first. With [chain] only
/// stores of that chain are considered. Stores farther than [maxMeters] are
/// left out, so a user in a city without the chain gets an empty list.
List<NearbyStore> nearestStores(
  List<Store> stores,
  GeoPoint from, {
  int limit = 3,
  String? chain,
  double maxMeters = 50000,
}) {
  final list = [
    for (final s in stores)
      if (chain == null || s.chain == chain) NearbyStore(s, distanceMeters(from, s.point)),
  ].where((n) => n.meters <= maxMeters).toList()
    ..sort((a, b) {
      final c = a.meters.compareTo(b.meters);
      return c != 0 ? c : a.store.id.compareTo(b.store.id);
    });
  return list.take(limit).toList();
}

/// The closest store of every chain, keyed by chain id.
Map<String, NearbyStore> nearestByChain(
  List<Store> stores,
  GeoPoint from, {
  double maxMeters = 50000,
}) {
  final result = <String, NearbyStore>{};
  for (final n in nearestStores(stores, from, limit: stores.length, maxMeters: maxMeters)) {
    result.putIfAbsent(n.store.chain, () => n);
  }
  return result;
}

/// "850 м", "1,2 км", "12 км".
String formatDistance(double meters) {
  if (meters < 1000) return '${(meters / 10).round() * 10} м';
  final km = meters / 1000;
  if (km < 10) return '${km.toStringAsFixed(1).replaceAll('.', ',')} км';
  return '${km.round()} км';
}
