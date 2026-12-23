import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';

const _prefix = 'rating_';

/// Personal 1-5 star ratings of recipes, saved on the device only.
/// A recipe without an entry is not rated.
class RatingsNotifier extends AsyncNotifier<Map<String, int>> {
  @override
  Future<Map<String, int>> build() async {
    final prefs = await SharedPreferences.getInstance();
    final result = <String, int>{};
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(_prefix)) continue;
      final stars = prefs.getInt(key) ?? 0;
      if (stars >= 1 && stars <= 5) result[key.substring(_prefix.length)] = stars;
    }
    return result;
  }

  /// Saves [stars] (1-5) for [recipeId]. Pass 0 to clear the rating.
  Future<void> rate(String recipeId, int stars) async {
    if (stars < 0 || stars > 5) {
      throw RangeError.range(stars, 0, 5, 'stars');
    }
    final prefs = await SharedPreferences.getInstance();
    final current = {...?state.value};
    if (stars == 0) {
      current.remove(recipeId);
      await checkWrite('$_prefix$recipeId', prefs.remove('$_prefix$recipeId'));
    } else {
      current[recipeId] = stars;
      await checkWrite('$_prefix$recipeId', prefs.setInt('$_prefix$recipeId', stars));
    }
    state = AsyncData(current);
  }
}

final ratingsProvider =
    AsyncNotifierProvider<RatingsNotifier, Map<String, int>>(RatingsNotifier.new);
