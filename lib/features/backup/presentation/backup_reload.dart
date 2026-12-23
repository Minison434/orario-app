import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:shared_preferences/shared_preferences.dart';

import '../../budget/data/budget_providers.dart';
import '../../collections/data/collections_provider.dart';
import '../../family/data/family_providers.dart';
import '../../nutrition/data/nutrition_providers.dart';
import '../../own_recipes/data/own_recipes_providers.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/data/week_templates_provider.dart';
import '../../portion/data/portion_providers.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../ratings/data/ratings_repository.dart';
import '../../saved/data/saved_recipes.dart';
import '../../settings/presentation/theme_mode_provider.dart';
import '../../shopping/data/extra_items_provider.dart';
import '../../shopping/data/pantry_provider.dart';
import '../../shopping/data/shopping_providers.dart';
import '../../shopping/data/store_providers.dart';

/// Drops everything held in memory about the keys of a backup and waits until
/// it is read again. Riverpod keeps the old value while reloading, so a change
/// made before that would write the old data over the restored one.
Future<void> reloadRestoredData(ProviderContainer container) async {
  container
    ..invalidate(familyProvider)
    ..invalidate(ownRecipesProvider)
    ..invalidate(savedRecipesProvider)
    ..invalidate(mealPlanProvider)
    ..invalidate(budgetProvider)
    ..invalidate(extraItemsProvider)
    ..invalidate(pantryProvider)
    ..invalidate(checkedItemsProvider)
    ..invalidate(collectionsProvider)
    ..invalidate(weekTemplatesProvider)
    ..invalidate(foodPreferencesProvider)
    ..invalidate(portionProfileProvider)
    ..invalidate(calorieGoalProvider)
    ..invalidate(selectedChainProvider)
    ..invalidate(ratingsProvider)
    ..invalidate(themeModeProvider);

  await Future.wait([
    _reload(container, familyProvider.future),
    _reload(container, ownRecipesProvider.future),
    _reload(container, savedRecipesProvider.future),
    _reload(container, mealPlanProvider.future),
    _reload(container, budgetProvider.future),
    _reload(container, extraItemsProvider.future),
    _reload(container, pantryProvider.future),
    _reload(container, checkedItemsProvider.future),
    _reload(container, collectionsProvider.future),
    _reload(container, weekTemplatesProvider.future),
    _reload(container, foodPreferencesProvider.future),
    _reload(container, portionProfileProvider.future),
    _reload(container, calorieGoalProvider.future),
    _reload(container, selectedChainProvider.future),
    _reload(container, ratingsProvider.future),
  ]);
  await _applyTheme(container);
}

/// One failed or never-ending load (a group that cannot be read) must not keep
/// the screen blocked.
Future<void> _reload<T>(ProviderContainer container, ProviderListenable<Future<T>> future) async {
  final sub = container.listen(future, (_, _) {});
  try {
    await sub.read().timeout(const Duration(seconds: 10));
  } catch (_) {
    // The screens of this provider show their own error.
  } finally {
    sub.close();
  }
}

/// The theme notifier remembers that the person picked a mode and then skips
/// loading, so the restored one is applied by hand.
Future<void> _applyTheme(ProviderContainer container) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final name = prefs.getString('theme_mode_v1');
    for (final mode in ThemeMode.values) {
      if (mode.name == name) {
        container.read(themeModeProvider);
        container.read(themeModeProvider.notifier).set(mode);
      }
    }
  } catch (_) {
    // No storage: the theme stays as it is.
  }
}
