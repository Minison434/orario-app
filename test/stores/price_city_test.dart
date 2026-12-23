import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/stores/data/location_providers.dart';
import 'package:my_app/features/stores/domain/price_city.dart';
import 'package:my_app/features/stores/domain/store_location.dart';
import 'package:my_app/features/stores/domain/user_location.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('priceCityIdFor', () {
    test('no place gives the default list', () {
      expect(priceCityIdFor(null), 'kyiv');
    });

    test('Kyiv and its surroundings use the Kyiv list', () {
      expect(priceCityIdFor(const GeoPoint(50.4474, 30.5226)), 'kyiv'); // Khreshchatyk
      expect(priceCityIdFor(const GeoPoint(50.35, 30.95)), 'kyiv'); // Brovary side
    });

    test('everywhere else the same real list is used (Lviv, Drohobych, Odesa, Kharkiv)', () {
      expect(priceCityIdFor(const GeoPoint(49.8419, 24.0315)), 'kyiv');
      expect(priceCityIdFor(const GeoPoint(49.35, 23.5)), 'kyiv');
      expect(priceCityIdFor(const GeoPoint(46.4825, 30.7233)), 'kyiv');
      expect(priceCityIdFor(const GeoPoint(49.9935, 36.2304)), 'kyiv');
    });
  });

  group('selectedCityProvider follows the saved place', () {
    test('real prices serve the whole country: a place in Lviv still gives Kyiv', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(userLocationProvider.future);
      expect(c.read(selectedCityProvider).id, 'kyiv');

      await c.read(userLocationProvider.notifier).useAddress(
            const FoundAddress(point: GeoPoint(49.8419, 24.0315), label: 'Львів, пл. Ринок, 1'),
          );
      expect(c.read(selectedCityProvider).id, 'kyiv');
      expect(c.read(selectedCityProvider).name, 'Київ');

      await c.read(userLocationProvider.notifier).clear();
      expect(c.read(selectedCityProvider).id, 'kyiv');
    });
  });
}
