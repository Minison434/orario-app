import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/stores/data/location_providers.dart';
import 'package:my_app/features/stores/data/location_service.dart';
import 'package:my_app/features/stores/domain/store_location.dart';
import 'package:my_app/features/stores/domain/user_location.dart';
import 'package:my_app/features/stores/presentation/my_location_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class FakeLocation implements LocationService {
  FakeLocation({this.point, this.problem, this.found = const []});

  final GeoPoint? point;
  final LocationProblem? problem;
  final List<FoundAddress> found;
  String? lastQuery;

  @override
  Future<GeoPoint> currentPosition() async {
    if (problem != null) throw LocationException(problem!);
    return point!;
  }

  @override
  Future<String?> describe(GeoPoint p) async => 'вул. Тестова, 1, Київ';

  @override
  Future<List<FoundAddress>> search(String query, {int limit = 4}) async {
    lastQuery = query;
    return found;
  }
}

ProviderContainer makeContainer(FakeLocation fake) {
  final c = ProviderContainer(overrides: [locationServiceProvider.overrideWithValue(fake)]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('UserLocation', () {
    test('round trip and damaged data', () {
      const loc = UserLocation(point: GeoPoint(50.45, 30.52), label: 'вул. А, 1', source: LocationSource.gps);
      final back = UserLocation.tryFromJson(loc.toJson());
      expect(back!.point, loc.point);
      expect(back.source, LocationSource.gps);
      expect(UserLocation.tryFromJson('x'), isNull);
      expect(UserLocation.tryFromJson({'lat': 'a', 'lon': 1, 'label': 'x'}), isNull);
      // Outside Ukraine is rejected.
      expect(UserLocation.tryFromJson({'lat': 10.0, 'lon': 10.0, 'label': 'x', 'source': 'gps'}), isNull);
    });

    test('address text is cleaned and limited', () {
      expect(cleanAddressQuery('  Київ,   вул.  Хрещатик 1 '), 'Київ, вул. Хрещатик 1');
      expect(cleanAddressQuery('ab'), isNull);
      expect(cleanAddressQuery('a' * 121), isNull);
    });
  });

  group('placeLabel', () {
    test('street, number and city; an unnamed street is left out', () {
      expect(placeLabel(street: 'вулиця Хрещатик', number: '1', city: 'Київ'), 'вулиця Хрещатик, 1, Київ');
      expect(placeLabel(street: 'вулиця Хрещатик', city: 'Київ'), 'вулиця Хрещатик, Київ');
      expect(placeLabel(street: 'Вулиця Без Назви', city: 'Київ'), 'Київ');
      expect(placeLabel(street: 'Unnamed Road', number: '3', city: 'Lviv'), 'Lviv');
      expect(placeLabel(street: ' ', city: ' '), isNull);
      expect(placeLabel(), isNull);
    });
  });

  group('UserLocationNotifier', () {
    test('GPS saves the place on the device and clear removes it', () async {
      final c = makeContainer(FakeLocation(point: const GeoPoint(50.45, 30.52)));
      expect(await c.read(userLocationProvider.future), isNull);
      await c.read(userLocationProvider.notifier).useGps();
      expect(c.read(userLocationProvider).value!.label, 'вул. Тестова, 1, Київ');
      expect((await SharedPreferences.getInstance()).getString('user_location_v1'), isNotNull);

      // A new container (app restart) reads it back.
      final again = makeContainer(FakeLocation());
      expect((await again.read(userLocationProvider.future))!.source, LocationSource.gps);

      await c.read(userLocationProvider.notifier).clear();
      expect(c.read(userLocationProvider).value, isNull);
      expect((await SharedPreferences.getInstance()).getString('user_location_v1'), isNull);
    });

    test('a refused permission throws and saves nothing', () async {
      final c = makeContainer(FakeLocation(problem: LocationProblem.deniedForever));
      await c.read(userLocationProvider.future);
      await expectLater(
        c.read(userLocationProvider.notifier).useGps(),
        throwsA(isA<LocationException>().having((e) => e.problem, 'problem', LocationProblem.deniedForever)),
      );
      expect(c.read(userLocationProvider).value, isNull);
    });

    test('a position outside Ukraine is not accepted', () async {
      final c = makeContainer(FakeLocation(point: const GeoPoint(40.7, -74.0)));
      await c.read(userLocationProvider.future);
      await expectLater(c.read(userLocationProvider.notifier).useGps(), throwsA(isA<LocationException>()));
      expect(c.read(userLocationProvider).value, isNull);
    });

    test('a damaged saved value is ignored', () async {
      SharedPreferences.setMockInitialValues({'user_location_v1': '{not json'});
      final c = makeContainer(FakeLocation());
      expect(await c.read(userLocationProvider.future), isNull);
    });
  });

  testWidgets('address screen: short text is refused, search result is saved', (tester) async {
    const found = FoundAddress(point: GeoPoint(50.4474, 30.5226), label: 'вул. Хрещатик, 1, Київ');
    final fake = FakeLocation(found: const [found]);
    final container = makeContainer(fake);
    final router = GoRouter(routes: [GoRoute(path: '/', builder: (_, _) => const MyLocationScreen())]);
    addTearDown(router.dispose);

    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();

    expect(find.text(S.useMyLocation), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'ab');
    await tester.tap(find.byTooltip(S.searchAddress));
    await tester.pump();
    expect(find.text(S.addressTooShort), findsOneWidget);
    expect(fake.lastQuery, isNull);

    await tester.enterText(find.byType(TextField), '  Київ, Хрещатик 1 ');
    await tester.tap(find.byTooltip(S.searchAddress));
    await tester.pump();
    await tester.pump();
    expect(fake.lastQuery, 'Київ, Хрещатик 1');
    expect(find.text('вул. Хрещатик, 1, Київ'), findsOneWidget);

    await tester.tap(find.text('вул. Хрещатик, 1, Київ'));
    await tester.pump();
    await tester.pump();
    final saved = container.read(userLocationProvider).value!;
    expect(saved.source, LocationSource.address);
    expect(saved.point, found.point);
    // The saved place shows with a delete button, and delete clears it.
    expect(find.text(S.deleteMyData), findsOneWidget);
    await tester.tap(find.text(S.deleteMyData));
    await tester.pump();
    await tester.pump();
    expect(container.read(userLocationProvider).value, isNull);
  });
}
