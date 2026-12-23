import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/collections/data/collections_provider.dart';
import 'package:my_app/features/collections/domain/recipe_collection.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _key = 'recipe_collections_v1';

ProviderContainer _container() {
  final c = ProviderContainer();
  addTearDown(c.dispose);
  return c;
}

Future<List<RecipeCollection>> _restart() =>
    _container().read(collectionsProvider.future);

void main() {
  test('create, rename and add survive a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final c = _container();
    await c.read(collectionsProvider.future);
    final n = c.read(collectionsProvider.notifier);

    final created = await n.create('Супи', color: 2, icon: 'soup');
    expect(created.error, isNull);
    final id = created.id!;
    expect(await n.rename(id, 'Борщи'), isNull);
    expect(await n.addRecipe(id, 'borscht'), isNull);

    final list = await _restart();
    expect(list.length, 1);
    expect(list.single.name, 'Борщи');
    expect(list.single.color, 2);
    expect(list.single.icon, 'soup');
    expect(list.single.recipeIds, ['borscht']);
  });

  test('concurrent creates and addRecipe calls lose nothing', () async {
    SharedPreferences.setMockInitialValues({});
    final c = _container();
    await c.read(collectionsProvider.future);
    final n = c.read(collectionsProvider.notifier);

    final created = await Future.wait([n.create('A'), n.create('B')]);
    expect(created.map((r) => r.error).toList(), [null, null]);
    expect(created.map((r) => r.id).toSet().length, 2);
    final id = created.first.id!;

    await Future.wait([for (var i = 0; i < 20; i++) n.addRecipe(id, 'r$i')]);
    expect(c.read(collectionsProvider).value!.length, 2);

    final list = await _restart();
    expect(list.length, 2);
    expect(list.firstWhere((x) => x.id == id).recipeIds.length, 20);
  });

  test('two concurrent creates with one name: exactly one wins', () async {
    SharedPreferences.setMockInitialValues({});
    final c = _container();
    await c.read(collectionsProvider.future);
    final n = c.read(collectionsProvider.notifier);

    final rs = await Future.wait([n.create('Супи'), n.create('СУПИ')]);
    expect(rs.where((r) => r.error == null).length, 1);
    expect(rs.where((r) => r.error == CollectionError.duplicateName).length, 1);
    expect((await _restart()).length, 1);
  });

  test('a call made before loading finished keeps stored collections', () async {
    final stored = encodeCollections([
      RecipeCollection(
        id: 'a',
        name: 'Старый',
        color: 0,
        icon: 'book',
        recipeIds: const ['r1'],
        createdAt: DateTime.utc(2026),
      ),
    ]);
    SharedPreferences.setMockInitialValues({_key: stored});
    final c = _container();
    final n = c.read(collectionsProvider.notifier);

    // Not awaited before the call: the initial load is still running.
    await n.create('Новый');

    final list = await _restart();
    expect(list.map((x) => x.name).toList(), ['Старый', 'Новый']);
    expect(list.first.recipeIds, ['r1']);
  });

  test('refused operations write nothing', () async {
    SharedPreferences.setMockInitialValues({});
    final c = _container();
    await c.read(collectionsProvider.future);
    final n = c.read(collectionsProvider.notifier);

    expect((await n.create('   ')).error, CollectionError.emptyName);
    expect(await n.rename('nope', 'X'), CollectionError.notFound);
    expect(await n.addRecipe('nope', 'r'), CollectionError.notFound);
    expect(await n.move('nope', 0), CollectionError.notFound);
    expect(c.read(collectionsProvider).value, isEmpty);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(_key), isFalse);
  });

  test('forget removes the recipe from every collection and persists', () async {
    SharedPreferences.setMockInitialValues({});
    final c = _container();
    await c.read(collectionsProvider.future);
    final n = c.read(collectionsProvider.notifier);

    final a = (await n.create('A')).id!;
    final b = (await n.create('B')).id!;
    await n.addRecipe(a, 'r1');
    await n.addRecipe(b, 'r1');
    await n.addRecipe(b, 'r2');
    await n.forget('r1');

    final list = await _restart();
    expect(list.firstWhere((x) => x.id == a).recipeIds, isEmpty);
    expect(list.firstWhere((x) => x.id == b).recipeIds, ['r2']);
  });

  test('deleting the last collection removes the stored key', () async {
    SharedPreferences.setMockInitialValues({});
    final c = _container();
    await c.read(collectionsProvider.future);
    final n = c.read(collectionsProvider.notifier);

    final id = (await n.create('A')).id!;
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.containsKey(_key), isTrue);

    expect(await n.delete(id), isNull);
    expect(c.read(collectionsProvider).value, isEmpty);
    expect(prefs.containsKey(_key), isFalse);
  });
}
