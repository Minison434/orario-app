import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';

const _key = 'saved_recipes_v1';

/// Most recipes that can be saved (a guard against a runaway list).
const maxSavedRecipes = 500;

/// True only when the stored list can be read back in full.
bool isSavedIntact(String raw) {
  try {
    final list = jsonDecode(raw);
    if (list is! List) return false;
    final unique = <String>{};
    for (final id in list) {
      if (id is! String || id.isEmpty || id.length > 80) return false;
      unique.add(id);
    }
    return unique.length <= maxSavedRecipes;
  } catch (_) {
    return false;
  }
}

/// Reads the saved ids; anything unreadable gives an empty list.
List<String> parseSaved(String? source) {
  if (source == null) return const [];
  try {
    final raw = jsonDecode(source);
    if (raw is! List) return const [];
    final seen = <String>{};
    return [
      for (final id in raw)
        if (id is String && id.isNotEmpty && id.length <= 80 && seen.add(id)) id,
    ].take(maxSavedRecipes).toList();
  } on FormatException {
    return const [];
  }
}

/// "Хочу приготувати": the recipes the person bookmarked, newest first, saved on the device only.
class SavedRecipesNotifier extends AsyncNotifier<List<String>> {
  Future<void> _queue = Future.value();

  /// Runs one mutation after the previous one and after the initial load.
  Future<T> _locked<T>(Future<T> Function() op) {
    final r = _queue.then((_) async {
      await future;
      return op();
    });
    _queue = r.then((_) {}, onError: (_) {});
    return r;
  }

  @override
  Future<List<String>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return parseSaved(await readSafe(prefs, _key, isSavedIntact));
  }

  Future<void> _save(List<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(
      prefs,
      _key,
      ids.isEmpty ? null : jsonEncode(ids),
      intact: isSavedIntact,
    );
    state = AsyncData(ids);
  }

  /// Saves the recipe at the top, or removes it when it is already saved.
  Future<void> toggle(String recipeId) => _locked(() {
        final ids = [...?state.value];
        if (ids.contains(recipeId)) return _save(ids..remove(recipeId));
        return _save([recipeId, ...ids].take(maxSavedRecipes).toList());
      });

  /// Drops one id from the saved list (a deleted own recipe).
  Future<void> forget(String recipeId) => _locked(() {
        final ids = [...?state.value];
        return ids.contains(recipeId) ? _save(ids..remove(recipeId)) : Future.value();
      });

}

final savedRecipesProvider =
    AsyncNotifierProvider<SavedRecipesNotifier, List<String>>(SavedRecipesNotifier.new);

/// The saved ids as a set; empty while loading.
final savedSetProvider = Provider<Set<String>>((ref) => {...?ref.watch(savedRecipesProvider).value});
