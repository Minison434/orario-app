import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/storage/safe_prefs.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/data/own_recipes_providers.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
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

OwnRecipe _recipe(String id, String title) => OwnRecipe(
      id: id,
      title: title,
      servings: 4,
      minutes: 60,
      lines: const [OwnLine(ingredientId: 'beet', amount: 300, unit: Unit.g)],
      steps: const ['Зваріть бульйон.'],
    );

/// One saved recipe, then a store whose writes fail.
Future<ProviderContainer> _container() async {
  SharedPreferences.setMockInitialValues({
    'own_recipes_v1': encodeOwnRecipes([_recipe('own_1', 'Мій борщ')]),
  });
  final before = await SharedPreferencesStorePlatform.instance.getAll();
  SharedPreferencesStorePlatform.instance = _FailingStore(before);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await container.read(ownRecipesProvider.future);
  return container;
}

List<String> _ids(ProviderContainer c) => [for (final r in c.read(ownRecipesProvider).requireValue) r.id];

void main() {
  test('a failed save throws and the list in memory stays as it was', () async {
    final c = await _container();
    final notifier = c.read(ownRecipesProvider.notifier);

    await expectLater(notifier.save(_recipe('own_2', 'Борщ другий')), throwsA(isA<StorageWriteException>()));
    expect(_ids(c), ['own_1']);
  });

  test('a failed remove throws and the recipe stays in the list', () async {
    final c = await _container();
    final notifier = c.read(ownRecipesProvider.notifier);

    await expectLater(notifier.remove('own_1'), throwsA(isA<StorageWriteException>()));
    expect(_ids(c), ['own_1']);
  });
}
