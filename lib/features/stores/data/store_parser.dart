import 'dart:convert';

import '../domain/store_location.dart';

/// Reads the stores seed: `{"source": "...", "stores": [ {...} ]}`.
/// Rejects duplicates and coordinates outside Ukraine.
List<Store> parseStores(String json) {
  final doc = jsonDecode(json) as Map<String, dynamic>;
  final seen = <String>{};
  final result = <Store>[];
  for (final raw in doc['stores'] as List<dynamic>) {
    final m = raw as Map<String, dynamic>;
    final id = m['id'] as String;
    if (!seen.add(id)) throw FormatException('Duplicate store id: $id');
    final lat = (m['lat'] as num).toDouble();
    final lon = (m['lon'] as num).toDouble();
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180 || !isInUkraine(GeoPoint(lat, lon))) {
      throw FormatException('Store $id is outside Ukraine: $lat, $lon');
    }
    final address = (m['address'] as String).trim();
    if (address.isEmpty) throw FormatException('Store $id has no address');
    result.add(Store(
      id: id,
      chain: m['chain'] as String,
      city: m['city'] as String,
      address: address,
      point: GeoPoint(lat, lon),
      approximate: m['approx'] == true,
    ));
  }
  return result;
}
