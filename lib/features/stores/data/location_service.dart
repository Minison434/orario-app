import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/widgets.dart' show Locale;

import 'package:geocoding/geocoding.dart' as geo;
import 'package:geolocator/geolocator.dart';

import '../domain/store_location.dart';
import '../domain/user_location.dart';

/// Reads the phone's position and finds addresses. The app talks to this
/// interface only, so tests use a fake instead of the real sensors.
abstract class LocationService {
  /// Current position. Asks for permission when needed, only when called
  /// (after the user pressed a button). Throws [LocationException].
  Future<GeoPoint> currentPosition();

  /// A short text for a point, or null when it cannot be found.
  Future<String?> describe(GeoPoint point);

  /// Places that match [query] (already cleaned), at most [limit].
  Future<List<FoundAddress>> search(String query, {int limit = 4});
}

/// Uses the Android/iOS location and geocoding services of the device.
/// No third-party server and no API key: the system geocoder is asked.
class DeviceLocationService implements LocationService {
  const DeviceLocationService();

  @override
  Future<GeoPoint> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      throw const LocationException(LocationProblem.serviceOff);
    }
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    switch (permission) {
      case LocationPermission.denied:
      case LocationPermission.unableToDetermine:
        throw const LocationException(LocationProblem.denied);
      case LocationPermission.deniedForever:
        throw const LocationException(LocationProblem.deniedForever);
      case LocationPermission.whileInUse:
      case LocationPermission.always:
        break;
    }
    try {
      final p = await Geolocator.getCurrentPosition(
        locationSettings: defaultTargetPlatform == TargetPlatform.android
            // The system LocationManager: no Google dialog, works without Google services.
            ? AndroidSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: const Duration(seconds: 20),
                forceLocationManager: true,
              )
            : const LocationSettings(
                accuracy: LocationAccuracy.high,
                timeLimit: Duration(seconds: 20),
              ),
      );
      return GeoPoint(p.latitude, p.longitude);
    } on TimeoutException {
      throw const LocationException(LocationProblem.timeout);
    } catch (_) {
      throw const LocationException(LocationProblem.unknown);
    }
  }

  @override
  Future<String?> describe(GeoPoint point) async {
    try {
      final marks = await geo.Geocoding().placemarkFromCoordinates(point.lat, point.lon, locale: const Locale('uk', 'UA'))
          .timeout(const Duration(seconds: 5));
      return marks.isEmpty ? null : _label(marks.first);
    } catch (_) {
      return null;
    }
  }

  @override
  Future<List<FoundAddress>> search(String query, {int limit = 4}) async {
    try {
      final places = await geo.Geocoding().locationFromAddress('$query, Україна', locale: const Locale('uk', 'UA'))
          .timeout(const Duration(seconds: 10));
      final result = <FoundAddress>[];
      for (final p in places.take(limit)) {
        final point = GeoPoint(p.latitude, p.longitude);
        if (!isInUkraine(point)) continue;
        result.add(FoundAddress(point: point, label: await describe(point) ?? query));
      }
      return result;
    } catch (_) {
      return const [];
    }
  }

  static String? _label(geo.Placemark m) => placeLabel(
        street: m.thoroughfare,
        number: m.subThoroughfare,
        city: (m.locality?.trim().isNotEmpty ?? false) ? m.locality : m.subAdministrativeArea,
      );
}

/// Text for a place: "вулиця Хрещатик, 1, Київ". A street the geocoder could
/// not name ("Вулиця Без Назви") is left out, so the person sees the city
/// instead of a meaningless street. Null when nothing useful is left.
String? placeLabel({String? street, String? number, String? city}) {
  final s = street?.trim() ?? '';
  final unnamed = RegExp(r'без\s+назви|unnamed|безымянн', caseSensitive: false, unicode: true).hasMatch(s);
  final n = number?.trim() ?? '';
  final c = city?.trim() ?? '';
  final parts = [
    if (s.isNotEmpty && !unnamed) n.isEmpty ? s : '$s, $n',
    if (c.isNotEmpty) c,
  ];
  return parts.isEmpty ? null : parts.join(', ');
}
