import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/ratings/data/ratings_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

ProviderContainer _container() {
  final c = ProviderContainer();
  addTearDown(c.dispose);
  return c;
}

void main() {
  group('personal ratings', () {
    test('start empty, save, change and clear', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _container();
      expect(await c.read(ratingsProvider.future), isEmpty);

      final notifier = c.read(ratingsProvider.notifier);
      await notifier.rate('borscht', 5);
      await notifier.rate('syrnyky', 3);
      expect(c.read(ratingsProvider).value, {'borscht': 5, 'syrnyky': 3});

      await notifier.rate('borscht', 4);
      expect(c.read(ratingsProvider).value!['borscht'], 4);

      await notifier.rate('syrnyky', 0);
      expect(c.read(ratingsProvider).value, {'borscht': 4});
    });

    test('are restored from device storage', () async {
      SharedPreferences.setMockInitialValues({
        'rating_borscht': 2,
        'rating_bad': 9, // out of range, ignored
        'other_key': 5,
      });
      final c = _container();
      expect(await c.read(ratingsProvider.future), {'borscht': 2});
    });

    test('are written to storage', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _container();
      await c.read(ratingsProvider.future);
      await c.read(ratingsProvider.notifier).rate('pork_pilaf', 5);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getInt('rating_pork_pilaf'), 5);
      await c.read(ratingsProvider.notifier).rate('pork_pilaf', 0);
      expect(prefs.containsKey('rating_pork_pilaf'), isFalse);
    });

    test('reject values outside 0-5', () async {
      SharedPreferences.setMockInitialValues({});
      final c = _container();
      await c.read(ratingsProvider.future);
      expect(() => c.read(ratingsProvider.notifier).rate('a', 6),
          throwsRangeError);
      expect(() => c.read(ratingsProvider.notifier).rate('a', -1),
          throwsRangeError);
    });
  });
}
