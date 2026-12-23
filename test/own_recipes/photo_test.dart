import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/data/own_recipes_providers.dart';
import 'package:my_app/features/own_recipes/data/photo_store.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:shared_preferences/shared_preferences.dart';

final jpegBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 0x00, 0x04, 0x00, 0x00, 0xFF, 0xDA, 0x00, 0x02, 0x11, 0x22, 0xFF, 0xD9]);

OwnRecipe recipe({String id = 'own_1', String? photo}) => OwnRecipe(
      id: id,
      title: 'Мій борщ',
      servings: 4,
      minutes: 60,
      lines: const [OwnLine(ingredientId: 'beet', amount: 300, unit: Unit.g)],
      steps: const ['Зваріть.'],
      photo: photo,
    );

void main() {
  late Directory dir;
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    dir = Directory.systemTemp.createTempSync('orario_photos_');
  });
  tearDown(() => dir.deleteSync(recursive: true));

  group('the files of the photos', () {
    test('a photo is saved under a safe name, each save under a new one', () async {
      final store = PhotoStore(dir.path);
      final a = await store.save('own_1', jpegBytes);
      await Future<void>.delayed(const Duration(milliseconds: 2));
      final b = await store.save('own_1', jpegBytes);
      expect(isSafePhotoName(a), isTrue);
      expect(a, startsWith('own_1_'));
      expect(a, endsWith('.jpg'));
      expect(a, isNot(b));
      expect(File('${dir.path}/$a').readAsBytesSync(), jpegBytes);
      expect(await store.exists(a), isTrue);
    });

    test('a deleted photo is gone, and deleting twice does no harm', () async {
      final store = PhotoStore(dir.path);
      final name = await store.save('own_1', jpegBytes);
      await store.delete(name);
      expect(await store.exists(name), isFalse);
      await store.delete(name);
      await store.delete(null);
    });

    test('a name with a path cannot reach files outside the folder', () async {
      final outside = File('${dir.parent.path}/orario_outside_${DateTime.now().microsecondsSinceEpoch}.jpg')
        ..writeAsBytesSync(jpegBytes);
      addTearDown(() {
        if (outside.existsSync()) outside.deleteSync();
      });
      final store = PhotoStore(dir.path);
      final name = '../${outside.uri.pathSegments.last}';
      expect(isSafePhotoName(name), isFalse);
      await store.delete(name);
      expect(outside.existsSync(), isTrue);
      expect(isSafePhotoName(r'..\x.jpg'), isFalse);
      expect(isSafePhotoName('a/b.jpg'), isFalse);
      expect(isSafePhotoName('x.gif'), isFalse);
      expect(isSafePhotoName('own_12_345.png'), isTrue);
    });
  });

  group('the photo in the recipe', () {
    test('survives saving; the path is made from the folder and the name', () {
      final back = readOwnRecipes(encodeOwnRecipes([recipe(photo: 'own_1_5.jpg')])).recipes.single;
      expect(back.photo, 'own_1_5.jpg');
      expect(back.toRecipe(photoDir: '/data/photos').photoPath, '/data/photos/own_1_5.jpg');
      expect(back.toRecipe().photoPath, isNull);
      expect(recipe().toRecipe(photoDir: '/data/photos').photoPath, isNull);
    });

    test('an unsafe name in saved data is ignored', () {
      const json = '[{"id":"own_1","title":"Борщ","servings":2,"minutes":10,"photo":"../../secret.jpg",'
          '"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":["раз"]}]';
      final list = readOwnRecipes(json).recipes;
      expect(list.single.photo, isNull);
    });

    test('withPhoto changes only the photo', () {
      final r = recipe(photo: 'a_1.jpg').withPhoto(null);
      expect(r.photo, isNull);
      expect(r.title, 'Мій борщ');
      expect(r.withPhoto('b_2.png').photo, 'b_2.png');
    });
  });

  test('deleting a recipe deletes its photo file too', () async {
    final c = ProviderContainer(overrides: [photoDirProvider.overrideWith((ref) async => dir.path)]);
    addTearDown(c.dispose);
    await c.read(ownRecipesProvider.future);
    final store = await c.read(photoStoreProvider.future);
    final name = await store.save('own_1', jpegBytes);
    final n = c.read(ownRecipesProvider.notifier);
    await n.save(recipe(photo: name));
    expect(await store.exists(name), isTrue);
    await n.remove('own_1');
    expect(await store.exists(name), isFalse);
    expect(c.read(ownRecipesProvider).value, isEmpty);
  });
}
