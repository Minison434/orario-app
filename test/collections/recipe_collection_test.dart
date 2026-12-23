import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/collections/domain/recipe_collection.dart';

final _day = DateTime.utc(2026, 1, 1);

RecipeCollection _col(
  String id,
  String name, {
  List<String> recipes = const [],
  int color = 0,
  String icon = 'book',
}) =>
    RecipeCollection(
      id: id,
      name: name,
      color: color,
      icon: icon,
      recipeIds: recipes,
      createdAt: _day,
    );

List<RecipeCollection> _ok(CollectionResult r) => switch (r) {
      CollectionOk(:final collections) => collections,
      CollectionFailure(:final error) => fail('expected ok, got $error'),
    };

CollectionError _fail(CollectionResult r) => switch (r) {
      CollectionFailure(:final error) => error,
      CollectionOk() => fail('expected a failure'),
    };

List<String> _ids(List<RecipeCollection> l) => [for (final c in l) c.id];

Map<String, Object?> _rec({
  required String id,
  required String name,
  Object? color = 0,
  Object? icon = 'book',
  Object? recipes,
  Object? created,
}) =>
    {
      'id': id,
      'name': name,
      'color': color,
      'icon': icon,
      'recipes': recipes ?? <String>[],
      'created': created ?? '2026-01-01T00:00:00.000Z',
    };

void main() {
  group('names', () {
    test('name is trimmed and stored trimmed', () {
      final all = _ok(createCollection([], id: 'a', name: '  Супи \t', createdAt: _day));
      expect(all.single.name, 'Супи');
    });

    test('empty after trim is refused', () {
      expect(
        _fail(createCollection([], id: 'a', name: '   ', createdAt: _day)),
        CollectionError.emptyName,
      );
    });

    test('length 1 and 40 are fine, 41 is refused', () {
      expect(_ok(createCollection([], id: 'a', name: 'x', createdAt: _day)).single.name, 'x');
      expect(
        _ok(createCollection([], id: 'a', name: 'я' * 40, createdAt: _day)).single.name.runes.length,
        40,
      );
      expect(
        _fail(createCollection([], id: 'a', name: 'я' * 41, createdAt: _day)),
        CollectionError.nameTooLong,
      );
    });

    test('length counts an emoji as one character', () {
      expect(
        _ok(createCollection([], id: 'a', name: '😀' * 40, createdAt: _day)).single.name.runes.length,
        40,
      );
      expect(
        _fail(createCollection([], id: 'a', name: '😀' * 41, createdAt: _day)),
        CollectionError.nameTooLong,
      );
    });

    test('duplicate name ignores case (Cyrillic)', () {
      final all = [_col('a', 'Супи')];
      expect(
        _fail(createCollection(all, id: 'b', name: 'СУПИ', createdAt: _day)),
        CollectionError.duplicateName,
      );
      expect(
        _fail(renameCollection([_col('a', 'Супи'), _col('b', 'Салат')], 'b', 'супи')),
        CollectionError.duplicateName,
      );
    });

    test('rename to own name in another case is allowed', () {
      final r = _ok(renameCollection([_col('a', 'Супи')], 'a', 'СУПИ'));
      expect(r.single.name, 'СУПИ');
    });

    test('rename of unknown id is notFound, checked before the name', () {
      expect(_fail(renameCollection([], 'x', '')), CollectionError.notFound);
    });
  });

  group('limits', () {
    test('50 collections max', () {
      final full = [for (var i = 0; i < 50; i++) _col('c$i', 'n$i')];
      expect(
        _fail(createCollection(full, id: 'x', name: 'new', createdAt: _day)),
        CollectionError.tooManyCollections,
      );
      expect(
        _ok(createCollection(full.take(49).toList(), id: 'x', name: 'new', createdAt: _day)).length,
        50,
      );
    });

    test('500 recipes max; a recipe already there is still a no-op', () {
      final ids = [for (var i = 0; i < 500; i++) 'r$i'];
      final all = [_col('a', 'A', recipes: ids)];
      expect(_fail(addRecipe(all, 'a', 'new')), CollectionError.collectionFull);
      expect(identical(_ok(addRecipe(all, 'a', 'r5')), all), isTrue);
      final fewer = [_col('a', 'A', recipes: ids.take(499).toList())];
      expect(_ok(addRecipe(fewer, 'a', 'new')).single.recipeIds.length, 500);
    });
  });

  group('recipes', () {
    test('addRecipe puts the newest at the top', () {
      final all = [_col('a', 'A', recipes: ['x', 'y'])];
      expect(_ok(addRecipe(all, 'a', 'z')).single.recipeIds, ['z', 'x', 'y']);
    });

    test('a recipe can sit in several collections', () {
      var all = [_col('a', 'A'), _col('b', 'B'), _col('c', 'C')];
      all = _ok(addRecipe(all, 'a', 'r'));
      all = _ok(addRecipe(all, 'b', 'r'));

      final cleaned = removeRecipeEverywhere(all, 'r');
      expect(cleaned.every((c) => c.recipeIds.isEmpty), isTrue);
      expect(identical(removeRecipeEverywhere(cleaned, 'r'), cleaned), isTrue);
    });

    test('invalid recipe ids are refused', () {
      final all = [_col('a', 'A')];
      expect(_fail(addRecipe(all, 'a', '')), CollectionError.invalidRecipe);
      expect(_fail(addRecipe(all, 'a', 'x' * 81)), CollectionError.invalidRecipe);
      expect(_ok(addRecipe(all, 'a', 'x' * 80)).single.recipeIds.single.length, 80);
    });

    test('removeRecipe of an absent recipe returns the same list', () {
      final all = [_col('a', 'A', recipes: ['x'])];
      expect(identical(_ok(removeRecipe(all, 'a', 'nope')), all), isTrue);
      expect(_ok(removeRecipe(all, 'a', 'x')).single.recipeIds, isEmpty);
      expect(_fail(removeRecipe(all, 'zz', 'x')), CollectionError.notFound);
    });

    test('moveRecipe uses the final index and clamps it', () {
      final all = [_col('a', 'A', recipes: ['a1', 'b', 'c'])];
      expect(_ok(moveRecipe(all, 'a', 'c', 0)).single.recipeIds, ['c', 'a1', 'b']);
      expect(_ok(moveRecipe(all, 'a', 'a1', 99)).single.recipeIds, ['b', 'c', 'a1']);
      expect(_ok(moveRecipe(all, 'a', 'b', -4)).single.recipeIds, ['b', 'a1', 'c']);
      expect(_fail(moveRecipe(all, 'a', 'nope', 0)), CollectionError.notFound);
      expect(_fail(moveRecipe(all, 'zz', 'a1', 0)), CollectionError.notFound);
      expect(identical(_ok(moveRecipe(all, 'a', 'b', 1)), all), isTrue);
    });
  });

  group('collections', () {
    test('new collection goes to the end', () {
      final all = [_col('a', 'A'), _col('b', 'B')];
      final r = _ok(createCollection(all, id: 'c', name: 'C', createdAt: _day));
      expect(_ids(r), ['a', 'b', 'c']);
    });

    test('default colour and icon when none given', () {
      final c = _ok(createCollection([], id: 'a', name: 'A', createdAt: _day)).single;
      expect(c.color, 0);
      expect(c.icon, 'book');
    });

    test('changeCollectionLook: null keeps, unknown becomes default', () {
      final all = [_col('a', 'A', color: 3, icon: 'fire')];
      final r1 = _ok(changeCollectionLook(all, 'a', color: 99)).single;
      expect(r1.color, defaultCollectionColor);
      expect(r1.icon, 'fire');
      final r2 = _ok(changeCollectionLook(all, 'a', icon: 'nope')).single;
      expect(r2.icon, defaultCollectionIcon);
      expect(r2.color, 3);
      final r3 = _ok(changeCollectionLook(all, 'a', color: 5, icon: 'soup')).single;
      expect(r3.color, 5);
      expect(r3.icon, 'soup');
      expect(identical(_ok(changeCollectionLook(all, 'a')), all), isTrue);
      expect(
        identical(_ok(changeCollectionLook(all, 'a', color: 3, icon: 'fire')), all),
        isTrue,
      );
      expect(
        _fail(changeCollectionLook(all, 'zz', color: 1)),
        CollectionError.notFound,
      );
    });

    test('normalizeColor and normalizeIcon', () {
      expect(normalizeColor(-1), 0);
      expect(normalizeColor(8), 0);
      expect(normalizeColor(7), 7);
      expect(normalizeColor('3'), 0);
      expect(normalizeColor(null), 0);
      expect(normalizeIcon('fire'), 'fire');
      expect(normalizeIcon('nope'), 'book');
      expect(normalizeIcon(1), 'book');
      expect(normalizeIcon(null), 'book');
    });

    test('deleteCollection', () {
      final all = [_col('a', 'A'), _col('b', 'B')];
      expect(_ids(_ok(deleteCollection(all, 'a'))), ['b']);
      expect(_fail(deleteCollection(all, 'zz')), CollectionError.notFound);
    });

    test('moveCollection clamps and keeps the order of the others', () {
      final all = [_col('a', 'A'), _col('b', 'B'), _col('c', 'C')];
      expect(_ids(_ok(moveCollection(all, 'a', 2))), ['b', 'c', 'a']);
      expect(_ids(_ok(moveCollection(all, 'c', -5))), ['c', 'a', 'b']);
      expect(_ids(_ok(moveCollection(all, 'a', 100))), ['b', 'c', 'a']);
      expect(identical(_ok(moveCollection(all, 'b', 1)), all), isTrue);
      expect(_fail(moveCollection(all, 'zz', 0)), CollectionError.notFound);
    });

    test('rename to the same name returns the same list', () {
      final all = [_col('a', 'Супи')];
      expect(identical(_ok(renameCollection(all, 'a', '  Супи ')), all), isTrue);
    });

    test('input list is never mutated', () {
      final all = [_col('a', 'A', recipes: ['x']), _col('b', 'B')];
      addRecipe(all, 'b', 'y');
      moveCollection(all, 'a', 1);
      deleteCollection(all, 'a');
      renameCollection(all, 'a', 'Z');
      removeRecipeEverywhere(all, 'x');
      expect(all.length, 2);
      expect(_ids(all), ['a', 'b']);
      expect(all.first.name, 'A');
      expect(all.first.recipeIds, ['x']);
      expect(all[1].recipeIds, isEmpty);
      expect(() => all.first.recipeIds.add('q'), throwsUnsupportedError);
    });
  });

  group('decodeCollections', () {
    test('damaged input gives an empty list', () {
      expect(decodeCollections(null), isEmpty);
      expect(decodeCollections('nope'), isEmpty);
      expect(decodeCollections('[]'), isEmpty);
      expect(decodeCollections('{"version":2,"collections":[]}'), isEmpty);
      expect(decodeCollections('{"version":1,"collections":"x"}'), isEmpty);
      expect(decodeCollections('{"collections":[]}'), isEmpty);
    });

    test('one bad record does not drop the others', () {
      final source = jsonEncode({
        'version': 1,
        'collections': [
          'junk',
          _rec(id: 'a', name: 'Супи'),
          {'name': 'no id'},
          _rec(id: '', name: 'Empty id'),
          _rec(id: 'x' * 81, name: 'Long id'),
          _rec(id: 'a', name: 'Dup id'),
          {'id': 'n', 'name': 5},
          _rec(id: 'e', name: '   '),
          _rec(id: 'd', name: 'СУПИ'),
          _rec(id: 'b', name: 'Салат'),
        ],
      });
      expect(_ids(decodeCollections(source)), ['a', 'b']);
    });

    test('unknown icon and colour get defaults', () {
      final source = jsonEncode({
        'version': 1,
        'collections': [
          _rec(id: 'a', name: 'A', color: 42, icon: 'nope'),
          _rec(id: 'b', name: 'B', color: '2', icon: 7),
        ],
      });
      final list = decodeCollections(source);
      expect(list[0].color, 0);
      expect(list[0].icon, 'book');
      expect(list[1].color, 0);
      expect(list[1].icon, 'book');
    });

    test('bad recipe lists: non-list gives empty, bad entries dropped', () {
      final source = jsonEncode({
        'version': 1,
        'collections': [
          _rec(id: 'a', name: 'A', recipes: 'nope'),
          _rec(id: 'b', name: 'B', recipes: ['r1', 'r1', '', 5, 'r2', 'x' * 81, null]),
        ],
      });
      final list = decodeCollections(source);
      expect(list[0].recipeIds, isEmpty);
      expect(list[1].recipeIds, ['r1', 'r2']);
    });

    test('more than 500 recipes keeps the first 500', () {
      final many = [for (var i = 0; i < 600; i++) 'r$i'];
      final source = jsonEncode({
        'version': 1,
        'collections': [_rec(id: 'a', name: 'A', recipes: many)],
      });
      final c = decodeCollections(source).single;
      expect(c.recipeIds.length, 500);
      expect(c.recipeIds.first, 'r0');
    });

    test('unparsable created date becomes epoch 0', () {
      final source = jsonEncode({
        'version': 1,
        'collections': [_rec(id: 'a', name: 'A', created: 'yesterday')],
      });
      expect(decodeCollections(source).single.createdAt, DateTime.fromMillisecondsSinceEpoch(0));
    });

    test('more than 50 collections keeps the first 50', () {
      final many = [for (var i = 0; i < 60; i++) _rec(id: 'c$i', name: 'n$i')];
      expect(
        decodeCollections(jsonEncode({'version': 1, 'collections': many})).length,
        50,
      );
    });

    test('encode then decode keeps everything', () {
      final src = [
        RecipeCollection(
          id: 'a',
          name: 'Супи',
          color: 2,
          icon: 'soup',
          recipeIds: const ['r1', 'r2'],
          createdAt: DateTime.utc(2026, 3, 4, 5, 6, 7),
        ),
        RecipeCollection(
          id: 'b',
          name: 'Торты',
          color: 7,
          icon: 'cake',
          recipeIds: const [],
          createdAt: DateTime.utc(2025, 12, 31),
        ),
      ];
      final encoded = encodeCollections(src);
      expect(encoded, contains('"version":1'));
      final back = decodeCollections(encoded);
      expect(_ids(back), ['a', 'b']);
      expect(back[0].name, 'Супи');
      expect(back[0].color, 2);
      expect(back[0].icon, 'soup');
      expect(back[0].recipeIds, ['r1', 'r2']);
      expect(back[0].createdAt, src[0].createdAt);
      expect(back[1].recipeIds, isEmpty);
      expect(back[1].createdAt, src[1].createdAt);
    });
  });
}
