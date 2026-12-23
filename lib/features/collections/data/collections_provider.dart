import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../domain/recipe_collection.dart' as rules;

const _key = 'recipe_collections_v1';

/// The person's recipe collections, stored on the device only.
/// Every change runs through one queue, so calls never overwrite each other.
class CollectionsNotifier extends AsyncNotifier<List<rules.RecipeCollection>> {
  Future<void> _queue = Future.value();

  @override
  Future<List<rules.RecipeCollection>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return rules.decodeCollections(
      await readSafe(prefs, _key, rules.isCollectionsIntact),
    );
  }

  /// Runs [op] after the previous write and after the initial load.
  /// Saves only when the list changed; returns the error, or null on success.
  Future<rules.CollectionError?> _apply(
    rules.CollectionResult Function(List<rules.RecipeCollection> all) op,
  ) {
    final result = _queue.then((_) async {
      await future;
      final all = state.value ?? const <rules.RecipeCollection>[];
      switch (op(all)) {
        case rules.CollectionFailure(:final error):
          return error;
        case rules.CollectionOk(:final collections):
          if (identical(collections, all)) return null;
          final prefs = await SharedPreferences.getInstance();
          await writeSafe(
            prefs,
            _key,
            collections.isEmpty ? null : rules.encodeCollections(collections),
            intact: rules.isCollectionsIntact,
          );
          state = AsyncData(collections);
          return null;
      }
    });
    // One failed write must not block the queue.
    _queue = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Makes a collection at the end. Returns its id, or the error.
  Future<({String? id, rules.CollectionError? error})> create(
    String name, {
    int color = rules.defaultCollectionColor,
    String icon = rules.defaultCollectionIcon,
  }) async {
    String? newId;
    final error = await _apply((all) {
      final base = 'col_${DateTime.now().microsecondsSinceEpoch}';
      var id = base;
      var n = 2;
      while (all.any((c) => c.id == id)) {
        id = '$base-${n++}';
      }
      final outcome = rules.createCollection(
        all,
        id: id,
        name: name,
        createdAt: DateTime.now(),
        color: color,
        icon: icon,
      );
      if (outcome is rules.CollectionOk) newId = id;
      return outcome;
    });
    return (id: error == null ? newId : null, error: error);
  }

  /// Renames collection [id].
  Future<rules.CollectionError?> rename(String id, String name) =>
      _apply((all) => rules.renameCollection(all, id, name));

  /// Changes colour and/or icon of collection [id]; null keeps the value.
  Future<rules.CollectionError?> changeLook(
    String id, {
    int? color,
    String? icon,
  }) =>
      _apply((all) =>
          rules.changeCollectionLook(all, id, color: color, icon: icon));

  /// Deletes collection [id].
  Future<rules.CollectionError?> delete(String id) =>
      _apply((all) => rules.deleteCollection(all, id));

  /// Puts [recipeId] at the top of collection [id].
  Future<rules.CollectionError?> addRecipe(String id, String recipeId) =>
      _apply((all) => rules.addRecipe(all, id, recipeId));

  /// Takes [recipeId] out of collection [id].
  Future<rules.CollectionError?> removeRecipe(String id, String recipeId) =>
      _apply((all) => rules.removeRecipe(all, id, recipeId));

  /// Moves collection [id] to [newIndex].
  Future<rules.CollectionError?> move(String id, int newIndex) =>
      _apply((all) => rules.moveCollection(all, id, newIndex));

  /// Moves [recipeId] inside collection [id] to [newIndex].
  Future<rules.CollectionError?> moveRecipe(
    String id,
    String recipeId,
    int newIndex,
  ) =>
      _apply((all) => rules.moveRecipe(all, id, recipeId, newIndex));

  /// Removes [recipeId] from every collection (a deleted own recipe).
  Future<void> forget(String recipeId) async {
    await _apply(
      (all) => rules.CollectionOk(rules.removeRecipeEverywhere(all, recipeId)),
    );
  }
}

/// All collections; loads from the device on first read.
final collectionsProvider = AsyncNotifierProvider<CollectionsNotifier,
    List<rules.RecipeCollection>>(CollectionsNotifier.new);
