import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/prices/presentation/price_label.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/stores/data/location_providers.dart';
import 'package:my_app/features/stores/domain/store_location.dart';
import 'package:my_app/features/stores/domain/user_location.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  final date = DateTime(2026, 10, 18);

  group('priceLabelFrom with approximate prices', () {
    test('real prices far from Kyiv are called approximate', () {
      expect(priceLabelFrom(sources: {'silpo.ua'}, date: date, approximate: true, today: DateTime(2026, 10, 20)), 'ціни орієнтовні, 18.10.2026');
      expect(priceLabelFrom(sources: {'silpo.ua'}, date: date, today: DateTime(2026, 10, 20)), '');
    });

    test('demo and mixed prices keep their own captions', () {
      expect(priceLabelFrom(sources: {demoSource}, date: date, approximate: true, today: DateTime(2026, 10, 20)), 'демо-ціна, 18.10.2026');
      expect(
        priceLabelFrom(sources: {'silpo.ua', demoSource}, date: date, approximate: true, today: DateTime(2026, 10, 20)),
        'частина цін демо, 18.10.2026',
      );
      expect(priceLabelFrom(sources: {}, date: null, approximate: true), 'ціни немає');
    });
  });

  group('pricesApproximateProvider', () {
    test('no place: not approximate; Kyiv: not; Odesa and Lviv: approximate; deleted: not', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(userLocationProvider.future);
      expect(c.read(pricesApproximateProvider), isFalse);

      final notifier = c.read(userLocationProvider.notifier);
      await notifier.useAddress(const FoundAddress(point: GeoPoint(50.4474, 30.5226), label: 'Київ, Хрещатик'));
      expect(c.read(pricesApproximateProvider), isFalse);

      await notifier.useAddress(const FoundAddress(point: GeoPoint(46.4825, 30.7233), label: 'Одеса, Дерибасівська'));
      expect(c.read(pricesApproximateProvider), isTrue);

      await notifier.useAddress(const FoundAddress(point: GeoPoint(49.8419, 24.0315), label: 'Львів, пл. Ринок'));
      expect(c.read(pricesApproximateProvider), isTrue);

      await notifier.clear();
      expect(c.read(pricesApproximateProvider), isFalse);
    });
  });
}
