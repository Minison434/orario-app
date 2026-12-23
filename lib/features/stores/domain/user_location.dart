import 'store_location.dart';

/// How the user's location was set.
enum LocationSource { gps, address }

/// The place the user shops from. Kept only on the device.
class UserLocation {
  const UserLocation({required this.point, required this.label, required this.source});

  final GeoPoint point;

  /// Text shown to the user, for example "вул. Хрещатик, 1, Київ".
  final String label;
  final LocationSource source;

  Map<String, Object> toJson() => {
        'lat': point.lat,
        'lon': point.lon,
        'label': label,
        'source': source.name,
      };

  /// Returns null when the saved data is damaged or outside Ukraine.
  static UserLocation? tryFromJson(Object? json) {
    if (json is! Map) return null;
    final lat = json['lat'];
    final lon = json['lon'];
    final label = json['label'];
    final source = json['source'];
    if (lat is! num || lon is! num || label is! String) return null;
    if (lat < -90 || lat > 90 || lon < -180 || lon > 180) return null;
    final point = GeoPoint(lat.toDouble(), lon.toDouble());
    if (!isInUkraine(point)) return null;
    return UserLocation(
      point: point,
      label: label,
      source: LocationSource.values.where((s) => s.name == source).firstOrNull ?? LocationSource.address,
    );
  }
}

/// Why the position could not be read.
enum LocationProblem {
  /// Location is switched off in the phone settings.
  serviceOff,

  /// The user said no to the permission this time.
  denied,

  /// The user said no and asked not to be asked again.
  deniedForever,

  /// No fix within the time limit.
  timeout,
  unknown,
}

class LocationException implements Exception {
  const LocationException(this.problem);

  final LocationProblem problem;

  @override
  String toString() => 'LocationException(${problem.name})';
}

/// One result of an address search.
class FoundAddress {
  const FoundAddress({required this.point, required this.label});

  final GeoPoint point;
  final String label;
}

/// Checks a search text before it is sent to the geocoder.
/// Returns the trimmed text, or null when it is too short or too long.
String? cleanAddressQuery(String raw) {
  final q = raw.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (q.length < 3 || q.length > 120) return null;
  return q;
}
