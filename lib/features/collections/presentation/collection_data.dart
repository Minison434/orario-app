import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../own_recipes/data/own_recipes_providers.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../../saved/data/saved_recipes.dart';
import '../data/collections_provider.dart';
import '../domain/recipe_collection.dart';

/// Everything the collection screens read.
typedef CollectionsData = ({
  Map<String, Recipe> recipesById,
  List<RecipeCollection> collections,
  List<String> saved,
});

/// The recipes of [ids] that still exist, in the same order.
List<Recipe> existingRecipes(Map<String, Recipe> byId, List<String> ids) =>
    [for (final id in ids) ?byId[id]];

/// One value for the catalog, the collections and the saved recipes: data when
/// all are there, otherwise an error if any failed, otherwise loading.
AsyncValue<CollectionsData> watchCollectionsData(WidgetRef ref) {
  final seed = ref.watch(seedDataProvider);
  final collections = ref.watch(collectionsProvider);
  final saved = ref.watch(savedRecipesProvider);
  if (seed.hasValue && collections.hasValue && saved.hasValue) {
    return AsyncData((
      recipesById: seed.requireValue.recipesById,
      collections: collections.requireValue,
      saved: saved.requireValue,
    ));
  }
  for (final value in <AsyncValue<Object?>>[seed, collections, saved]) {
    if (value.hasError) {
      return AsyncError(value.error!, value.stackTrace ?? StackTrace.empty);
    }
  }
  return const AsyncLoading();
}

/// Loads again whatever failed.
void retryCollectionsData(WidgetRef ref) {
  if (ref.read(seedDataProvider).hasError) {
    ref.invalidate(baseSeedProvider);
    ref.invalidate(ownRecipesProvider);
    ref.invalidate(seedDataProvider);
  }
  if (ref.read(collectionsProvider).hasError) {
    ref.invalidate(collectionsProvider);
  }
  if (ref.read(savedRecipesProvider).hasError) {
    ref.invalidate(savedRecipesProvider);
  }
}
