import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/stores/data/store_parser.dart';
import 'package:my_app/features/stores/domain/store_location.dart';

Store store(String id, String chain, double lat, double lon) => Store(
      id: id,
      chain: chain,
      city: 'Test',
      address: 'вул. Тестова, 1',
      point: GeoPoint(lat, lon),
    );

void main() {
  group('distance', () {
    test('same point is zero, one degree of longitude on the equator is 111 km', () {
      expect(distanceMeters(const GeoPoint(50, 30), const GeoPoint(50, 30)), 0);
      expect(distanceMeters(const GeoPoint(0, 0), const GeoPoint(0, 1)), closeTo(111195, 100));
    });

    test('Kyiv to Lviv is about 468 km', () {
      const kyiv = GeoPoint(50.4501, 30.5234);
      const lviv = GeoPoint(49.8397, 24.0297);
      expect(distanceMeters(kyiv, lviv) / 1000, closeTo(468, 5));
      expect(distanceMeters(lviv, kyiv), closeTo(distanceMeters(kyiv, lviv), 0.001));
    });

    test('formatDistance: metres rounded to 10, km with a comma', () {
      expect(formatDistance(0), '0 м');
      expect(formatDistance(847), '850 м');
      expect(formatDistance(1234), '1,2 км');
      expect(formatDistance(12400), '12 км');
    });
  });

  group('nearestStores', () {
    const here = GeoPoint(50.45, 30.52);
    final stores = [
      store('far', 'silpo', 50.50, 30.60),
      store('near', 'silpo', 50.451, 30.521),
      store('mid', 'fora', 50.46, 30.53),
      store('other_city', 'silpo', 49.84, 24.03),
    ];

    test('sorted by distance, limited', () {
      final n = nearestStores(stores, here, limit: 2);
      expect(n.map((x) => x.store.id), ['near', 'mid']);
      expect(n.first.meters, lessThan(n.last.meters));
    });

    test('chain filter and max distance', () {
      expect(nearestStores(stores, here, chain: 'silpo').map((x) => x.store.id), ['near', 'far']);
      expect(nearestStores(stores, here, maxMeters: 200).map((x) => x.store.id), ['near']);
      expect(nearestStores(stores, const GeoPoint(46.48, 30.72)), isEmpty);
    });

    test('closest store of every chain', () {
      final m = nearestByChain(stores, here);
      expect(m.keys, containsAll(['silpo', 'fora']));
      expect(m['silpo']!.store.id, 'near');
      expect(m['fora']!.store.id, 'mid');
    });

    test('equal distances are ordered by id, so the result is stable', () {
      final twins = [store('b', 'x', 50.0, 30.0), store('a', 'x', 50.0, 30.0)];
      expect(nearestStores(twins, const GeoPoint(50.1, 30.0)).map((x) => x.store.id), ['a', 'b']);
    });
  });

  group('stores seed', () {
    final stores = parseStores(File('assets/seed/stores_silpo.json').readAsStringSync());

    test('every store lies inside Ukraine, Kyiv and Lviv stores inside their city', () {
      for (final s in stores) {
        expect(isInUkraine(s.point), isTrue, reason: s.id);
        final inCity = switch (s.city) {
          'Київ' => s.point.lat >= 50.2 && s.point.lat <= 50.65 && s.point.lon >= 30.2 && s.point.lon <= 30.85,
          'Львів' => s.point.lat >= 49.75 && s.point.lat <= 49.92 && s.point.lon >= 23.9 && s.point.lon <= 24.15,
          _ => true,
        };
        expect(inCity, isTrue, reason: '${s.id} ${s.address}');
      }
    });

  });

  group('parser', () {
    test('rejects duplicates and coordinates outside Ukraine', () {
      const one = '{"id":"a","chain":"x","city":"К","address":"вул. А, 1","lat":50.4,"lon":30.5}';
      expect(parseStores('{"stores":[$one]}').single.id, 'a');
      expect(() => parseStores('{"stores":[$one,$one]}'), throwsFormatException);
      expect(
        () => parseStores('{"stores":[{"id":"b","chain":"x","city":"К","address":"вул. А, 1","lat":30.5,"lon":50.4}]}'),
        throwsFormatException,
      );
    });
  });
}
