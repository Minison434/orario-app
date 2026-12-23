import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/storage/safe_prefs.dart';
import 'package:my_app/features/ratings/data/ratings_repository.dart';
import 'package:my_app/features/shopping/data/store_providers.dart';
import 'package:my_app/features/stores/data/location_providers.dart';
import 'package:my_app/features/stores/domain/store_location.dart';
import 'package:my_app/features/stores/domain/user_location.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';

/// Keeps the data, but every write is reported as failed.
class _FailingStore extends InMemorySharedPreferencesStore {
  // ignore: use_super_parameters
  _FailingStore(Map<String, Object> data) : super.withData(data);

  @override
  Future<bool> setValue(String valueType, String key, Object value) async => false;

  @override
  Future<bool> remove(String key) async => false;
}

/// Empty preferences, then a store whose writes fail.
Future<ProviderContainer> _container() async {
  SharedPreferences.setMockInitialValues({});
  final before = await SharedPreferencesStorePlatform.instance.getAll();
  SharedPreferencesStorePlatform.instance = _FailingStore(before);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('a failed rate throws StorageWriteException and the state stays', () async {
    final c = await _container();
    await c.read(ratingsProvider.future);
    final notifier = c.read(ratingsProvider.notifier);

    await expectLater(
      notifier.rate('r_1', 4),
      throwsA(isA<StorageWriteException>()),
    );
    expect(c.read(ratingsProvider).requireValue, isEmpty);
  });

  test('a failed chain select throws StorageWriteException and the state stays', () async {
    final c = await _container();
    await c.read(selectedChainProvider.future);
    final notifier = c.read(selectedChainProvider.notifier);

    await expectLater(
      notifier.select('silpo'),
      throwsA(isA<StorageWriteException>()),
    );
    expect(c.read(selectedChainProvider).requireValue, isNull);
  });

  test('a failed useAddress throws StorageWriteException and the location stays', () async {
    final c = await _container();
    await c.read(userLocationProvider.future);
    final notifier = c.read(userLocationProvider.notifier);

    await expectLater(
      notifier.useAddress(const FoundAddress(point: GeoPoint(50.45, 30.52), label: 'Київ')),
      throwsA(isA<StorageWriteException>()),
    );
    expect(c.read(userLocationProvider).requireValue, isNull);
  });
}
