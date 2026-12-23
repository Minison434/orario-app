import 'store_location.dart';

/// Cities that have their own price list, with a point in the centre, to match
/// a user to the nearest one. Only Kyiv has real prices; a spot check of Silpo
/// in Lviv (20.10.2026) found the same prices for 4 of 6 items and 1-5 % lower
/// for the other two, so the Kyiv list serves the whole country. Lviv has only
/// demo prices and is no longer a separate list.
const priceCityCenters = <String, GeoPoint>{
  'kyiv': GeoPoint(50.4501, 30.5234),
};

const defaultPriceCityId = 'kyiv';

/// The price list that fits [place]: the nearest price city within
/// [maxMeters]. Without a place, or farther away (Lviv, Odesa, Kharkiv), the
/// default list is used (real prices read in Kyiv, approximate elsewhere).
String priceCityIdFor(GeoPoint? place, {double maxMeters = 100000}) {
  if (place == null) return defaultPriceCityId;
  String best = defaultPriceCityId;
  var bestMeters = double.infinity;
  for (final entry in priceCityCenters.entries) {
    final d = distanceMeters(place, entry.value);
    if (d < bestMeters) {
      bestMeters = d;
      best = entry.key;
    }
  }
  return bestMeters <= maxMeters ? best : defaultPriceCityId;
}
