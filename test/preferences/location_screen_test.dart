import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/l10n/s_s9b.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/stores/data/location_providers.dart';
import 'package:my_app/features/stores/data/location_service.dart';
import 'package:my_app/features/stores/domain/store_location.dart';
import 'package:my_app/features/stores/domain/user_location.dart';
import 'package:my_app/features/stores/presentation/my_location_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Fake implements LocationService {
  int calls = 0;

  @override
  Future<GeoPoint> currentPosition() async {
    calls++;
    throw const LocationException(LocationProblem.denied);
  }

  @override
  Future<String?> describe(GeoPoint point) async {
    calls++;
    return null;
  }

  @override
  Future<List<FoundAddress>> search(String query, {int limit = 4}) async {
    calls++;
    return const [];
  }
}

class _Loading extends UserLocationNotifier {
  @override
  Future<UserLocation?> build() => Future.any([]);
}

class _Broken extends UserLocationNotifier {
  @override
  Future<UserLocation?> build() async => throw StateError('broken');
}

Future<ProviderContainer> _open(
  WidgetTester tester,
  _Fake fake, {
  UserLocationNotifier Function()? notifier,
  Size size = const Size(420, 2000),
  double scale = 1,
  bool settle = true,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  tester.platformDispatcher.textScaleFactorTestValue = scale;
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  final container = ProviderContainer(retry: (_, _) => null, overrides: [
    locationServiceProvider.overrideWithValue(fake),
    if (notifier != null) userLocationProvider.overrideWith(notifier),
  ]);
  addTearDown(container.dispose);
  final router = GoRouter(routes: [
    GoRoute(path: '/', builder: (_, _) => const Scaffold(body: Text('home'))),
    GoRoute(path: '/place', builder: (_, _) => const MyLocationScreen()),
  ]);
  addTearDown(router.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
  ));
  router.push('/place');
  if (settle) {
    await tester.pumpAndSettle();
  } else {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }
  return container;
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('opening asks nothing from the phone', (tester) async {
    final fake = _Fake();
    await _open(tester, fake);
    expect(fake.calls, 0);
    expect(find.byTooltip(S.searchAddress), findsOneWidget);
    expect(find.text(SS9b.pickCity), findsOneWidget);
    expect(find.text('Львів'), findsNothing);
    await tester.tap(find.text(SS9b.pickCity));
    await tester.pumpAndSettle();
    expect(find.text(SS9b.cityNote), findsOneWidget);
  });

  testWidgets('a refusal shows a message and the cities stay', (tester) async {
    final fake = _Fake();
    await _open(tester, fake);
    await tester.tap(find.text(S.useMyLocation));
    await tester.pumpAndSettle();
    expect(fake.calls, 1);
    expect(find.text(S.locationDenied), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Полтава'), findsOneWidget);
  });

  testWidgets('choosing a city saves the place and goes back', (tester) async {
    final c = await _open(tester, _Fake());
    await tester.tap(find.text(SS9b.pickCity));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Львів'));
    await tester.pumpAndSettle();
    final saved = c.read(userLocationProvider).value!;
    expect(saved.label, 'Львів');
    expect(saved.point, const GeoPoint(49.8397, 24.0297));
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('loading shows a skeleton, the search stays', (tester) async {
    await _open(tester, _Fake(), notifier: _Loading.new, settle: false);
    expect(find.byType(Skeleton), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('a read error is said in a line', (tester) async {
    await _open(tester, _Fake(), notifier: _Broken.new);
    expect(find.text(SS9b.placeReadFailed), findsOneWidget);
  });

  testWidgets('narrow phone with huge text does not overflow', (tester) async {
    SharedPreferences.setMockInitialValues({
      'user_location_v1':
          '{"lat":50.45,"lon":30.52,"label":"вулиця Дуже Довга Назва Вулиці, 123, Київ","source":"address"}',
    });
    await _open(tester, _Fake(), size: const Size(320, 640), scale: 2);
    for (var i = 0; i < 12; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}
