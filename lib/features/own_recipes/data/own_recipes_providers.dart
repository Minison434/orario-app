import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../../collections/data/collections_provider.dart';
import '../../saved/data/saved_recipes.dart';
import '../domain/own_recipe.dart';
import 'photo_store.dart';

const _ownKey = 'own_recipes_v1';

/// Copy of a damaged stored list, so that the next save does not lose it.
const _corruptKey = 'own_recipes_v1_corrupt';

/// The recipes the person wrote, saved on the device.
class OwnRecipesNotifier extends AsyncNotifier<List<OwnRecipe>> {
  @override
  Future<List<OwnRecipe>> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_ownKey);
    final read = readOwnRecipes(raw);
    if (raw != null && read.damaged) await _keepSpare(prefs, raw);
    return read.recipes;
  }

  /// Keeps [raw] under the first corrupt key that is free or already holds it;
  /// an older different copy is never overwritten.
  Future<void> _keepSpare(SharedPreferences prefs, String raw) async {
    for (var i = 1;; i++) {
      final key = i == 1 ? _corruptKey : '${_corruptKey}_$i';
      final old = prefs.getString(key);
      if (old == null || old == raw) {
        if (old != raw) await prefs.setString(key, raw);
        return;
      }
    }
  }

  List<OwnRecipe> get _all => [...?state.value];

  /// Writes first and changes the state only after a successful write.
  /// Throws [StorageWriteException] when the write fails; nothing changes then.
  Future<void> _save(List<OwnRecipe> list) async {
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(prefs, _ownKey, list.isEmpty ? null : encodeOwnRecipes(list));
    state = AsyncData(list);
  }

  /// A new id that is not used yet.
  String newId() => 'own_${DateTime.now().microsecondsSinceEpoch}';

  /// Saves a new recipe, or replaces the one with the same id. Returns false
  /// when the limit of [maxOwnRecipes] is reached. Throws [StorageWriteException]
  /// when the write fails.
  Future<bool> save(OwnRecipe recipe) async {
    await future;
    final list = _all;
    final at = list.indexWhere((r) => r.id == recipe.id);
    if (at < 0) {
      if (list.length >= maxOwnRecipes) return false;
      list.add(recipe.createdAt == null ? recipe.withCreatedAt(DateTime.now()) : recipe);
    } else {
      list[at] = recipe.keeping(list[at]);
    }
    await _save(list);
    return true;
  }

  /// Deletes the recipe and its photo. Throws [StorageWriteException] when the
  /// list cannot be written; then the saved list, collections and photo stay as they were.
  Future<void> remove(String id) async {
    await future;
    final gone = _all.where((r) => r.id == id).firstOrNull;
    await _save(_all.where((r) => r.id != id).toList());
    await ref.read(savedRecipesProvider.notifier).forget(id);
    await ref.read(collectionsProvider.notifier).forget(id);
    final photo = gone?.photo;
    if (photo != null) {
      final store = await ref.read(photoStoreProvider.future);
      await store.delete(photo);
    }
  }
}

final ownRecipesProvider =
    AsyncNotifierProvider<OwnRecipesNotifier, List<OwnRecipe>>(OwnRecipesNotifier.new);
