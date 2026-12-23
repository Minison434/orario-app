import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';

import '../domain/store_location.dart';
import '../domain/user_location.dart';
import 'location_service.dart';
import 'store_parser.dart';

const _locationKey = 'user_location_v1';

/// The real sensors; tests replace this with a fake.
final Provider<LocationService> locationServiceProvider =
    Provider<LocationService>((ref) => const DeviceLocationService());

/// True only in the real app: whether to ask for the place on first launch.
/// Tests leave it false so no dialog appears.
final Provider<bool> locationPromptEnabledProvider = Provider<bool>((ref) => false);

/// The user's place, saved only on this device. Null when not set.
class UserLocationNotifier extends AsyncNotifier<UserLocation?> {
  @override
  Future<UserLocation?> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_locationKey);
    if (raw == null) return null;
    try {
      return UserLocation.tryFromJson(jsonDecode(raw));
    } catch (_) {
      return null;
    }
  }

  Future<void> _save(UserLocation? value) async {
    final prefs = await SharedPreferences.getInstance();
    if (value == null) {
      await checkWrite(_locationKey, prefs.remove(_locationKey));
    } else {
      await checkWrite(_locationKey, prefs.setString(_locationKey, jsonEncode(value.toJson())));
    }
    state = AsyncData(value);
  }

  /// Reads the phone position (asks for permission) and saves it.
  /// Throws [LocationException] when that is not possible.
  Future<void> useGps() async {
    final service = ref.read(locationServiceProvider);
    final point = await service.currentPosition();
    if (!isInUkraine(point)) {
      throw const LocationException(LocationProblem.unknown);
    }
    final label = await service.describe(point) ?? 'Ваше місцезнаходження';
    await _save(UserLocation(point: point, label: label, source: LocationSource.gps));
  }

  Future<void> useAddress(FoundAddress address) => _save(
        UserLocation(point: address.point, label: address.label, source: LocationSource.address),
      );

  /// Removes the saved place from the device.
  Future<void> clear() => _save(null);
}

final AsyncNotifierProvider<UserLocationNotifier, UserLocation?> userLocationProvider =
    AsyncNotifierProvider<UserLocationNotifier, UserLocation?>(UserLocationNotifier.new);

/// All known stores (bundled seed).
final FutureProvider<List<Store>> storesProvider = FutureProvider<List<Store>>((ref) async {
  final stores = <Store>[];
  for (final name in storeSeedFiles) {
    stores.addAll(parseStores(await rootBundle.loadString('assets/seed/$name')));
  }
  return stores;
});

/// Seed files with store lists, one per chain.
const List<String> storeSeedFiles = <String>[
  'stores_silpo.json',
  'stores_fora.json',
  'stores_novus.json',
  'stores_atb.json',
];

/// The closest store of every chain to the user, within 50 km. Empty when the
/// place or the stores are not known yet.
final Provider<Map<String, NearbyStore>> nearestStoresProvider =
    Provider<Map<String, NearbyStore>>((ref) {
  final place = ref.watch(userLocationProvider).value;
  final stores = ref.watch(storesProvider).value;
  if (place == null || stores == null) return const {};
  return nearestByChain(stores, place.point);
});
