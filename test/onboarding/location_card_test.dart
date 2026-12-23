import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/stores/data/location_providers.dart';
import 'package:my_app/features/stores/domain/store_location.dart';
import 'package:my_app/features/stores/domain/user_location.dart';
import 'package:my_app/features/stores/presentation/location_prompt.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _seen = 'location_prompt_seen_v1';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  ProviderContainer open({bool enabled = true}) {
    final container = ProviderContainer(
      overrides: [locationPromptEnabledProvider.overrideWithValue(enabled)],
    );
    addTearDown(container.dispose);
    container.listen(locationCardProvider, (_, _) {});
    return container;
  }

  test('asks until "later", and remembers it', () async {
    SharedPreferences.setMockInitialValues({});
    final c = open();
    expect(await c.read(locationCardProvider.future), isTrue);
    await c.read(locationCardProvider.notifier).later();
    expect(c.read(locationCardProvider).value, isFalse);
    expect((await SharedPreferences.getInstance()).getBool(_seen), isTrue);
    expect(await open().read(locationCardProvider.future), isFalse);
  });

  test('is silent when disabled or when the place is known', () async {
    SharedPreferences.setMockInitialValues({});
    expect(await open(enabled: false).read(locationCardProvider.future), isFalse);

    final c = open();
    expect(await c.read(locationCardProvider.future), isTrue);
    await c.read(userLocationProvider.notifier).useAddress(
          const FoundAddress(point: GeoPoint(50.45, 30.52), label: 'Київ'),
        );
    expect(await c.read(locationCardProvider.future), isFalse);
  });

}
