import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../domain/food_preferences.dart';
import '../domain/recipe_fit.dart';

const _prefsKey = 'food_prefs_v1';

/// True only when the stored settings are a JSON object (nothing would be lost).
bool isPrefsIntact(String raw) {
  try {
    return jsonDecode(raw) is Map<String, dynamic>;
  } catch (_) {
    return false;
  }
}

/// Food settings, saved on the device only.
class FoodPreferencesNotifier extends AsyncNotifier<FoodPreferences> {
  @override
  Future<FoodPreferences> build() async {
    final prefs = await SharedPreferences.getInstance();
    return FoodPreferences.fromJson(await readSafe(prefs, _prefsKey, isPrefsIntact));
  }

  Future<void> save(FoodPreferences value) async {
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(prefs, _prefsKey, value.toJson(), intact: isPrefsIntact);
    state = AsyncData(value);
  }

  /// Removes the saved settings and their damaged copies ("delete my data").
  Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(prefs, _prefsKey, null);
    for (final slot in corruptSlotKeys(_prefsKey)) {
      await checkWrite(slot, prefs.remove(slot));
    }
    state = const AsyncData(FoodPreferences.defaults);
  }
}

final foodPreferencesProvider =
    AsyncNotifierProvider<FoodPreferencesNotifier, FoodPreferences>(FoodPreferencesNotifier.new);

/// The current settings; defaults until they are loaded.
final foodPreferencesValueProvider = Provider<FoodPreferences>(
  (ref) => ref.watch(foodPreferencesProvider).value ?? FoodPreferences.defaults,
);

/// Whether a dish fits the person's food settings (no avoided allergen, the
/// needed equipment is there). Everything fits until the data is loaded.
final recipeFitProvider = Provider<bool Function(Recipe)>((ref) {
  final prefs = ref.watch(foodPreferencesValueProvider);
  final ingredients = ref.watch(seedDataProvider).value?.ingredients;
  if (ingredients == null) return (_) => true;
  return (recipe) => recipeFits(recipe, ingredients, prefs);
});

/// Like [recipeFitProvider], for dishes picked automatically (see [recipeFitsAuto]).
final recipeAutoFitProvider = Provider<bool Function(Recipe)>((ref) {
  final prefs = ref.watch(foodPreferencesValueProvider);
  final ingredients = ref.watch(seedDataProvider).value?.ingredients;
  if (ingredients == null) return (_) => true;
  return (recipe) => recipeFitsAuto(recipe, ingredients, prefs);
});
