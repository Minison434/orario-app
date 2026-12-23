import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_r1.dart';
import '../../../core/l10n/s_s10.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../../core/widgets/widgets.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/presentation/catalog/catalog_recipe_tile.dart';
import '../../recipes/presentation/recipe_visual.dart';
import '../data/collections_provider.dart';
import '../domain/recipe_collection.dart';
import 'collection_data.dart';
import 'collection_form_sheet.dart';

/// Id of the system collection "Хочу приготувати".
const _savedId = 'saved';

enum _Action { edit, reorder, delete }

/// Runs one change and tells the person when it did not happen.
/// Returns true when it did.
Future<bool> _guard(
  ScaffoldMessengerState messenger,
  Future<CollectionError?> Function() change,
) async {
  String phrase;
  try {
    final error = await change();
    if (error == null) return true;
    phrase = SS10.error(error);
  } on StorageWriteException {
    phrase = SS10.saveFailed;
  } on StateError {
    phrase = SS10.saveFailed;
  }
  messenger.showSnackBar(SnackBar(content: Text(phrase)));
  return false;
}

/// A snackbar with "Повернути" that still goes away by itself.
SnackBar _undoBar(String text, VoidCallback onUndo) => SnackBar(
      content: Text(text),
      persist: false,
      action: SnackBarAction(label: SS10.undo, onPressed: onUndo),
    );

/// One collection, opened by id.
class CollectionScreen extends ConsumerStatefulWidget {
  const CollectionScreen({super.key, required this.collectionId});

  final String collectionId;

  @override
  ConsumerState<CollectionScreen> createState() => _CollectionScreenState();
}

class _CollectionScreenState extends ConsumerState<CollectionScreen> {
  bool _ordering = false;

  /// The collection being deleted: it stays on screen until the screen is left.
  RecipeCollection? _leaving;

  CollectionsNotifier get _notifier =>
      ref.read(collectionsProvider.notifier);

  @override
  Widget build(BuildContext context) {
    final value = watchCollectionsData(ref);
    final data = value.value;
    final isSaved = widget.collectionId == _savedId;
    RecipeCollection? collection;
    if (!isSaved) {
      for (final c in data?.collections ?? const <RecipeCollection>[]) {
        if (c.id == widget.collectionId) collection = c;
      }
      collection ??= _leaving;
    }
    final found = data != null && (isSaved || collection != null);
    final recipes = found
        ? existingRecipes(
            data.recipesById,
            isSaved ? data.saved : collection!.recipeIds,
          )
        : const <Recipe>[];
    final ordering = _ordering && collection != null && recipes.isNotEmpty;

    return PopScope(
      canPop: !ordering,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _ordering = false);
      },
      child: OPage.slivers(
        title: isSaved ? SS10.savedTitle : collection?.name ?? SR1.collection,
        subtitle: found ? SS10.recipeCount(recipes.length) : null,
        actions: [
          if (collection != null && !ordering)
            _menu(collection, canReorder: recipes.isNotEmpty),
        ],
        bottomBar: ordering
            ? ActionBar(
                primaryLabel: SS10.done,
                onPrimary: () => setState(() => _ordering = false),
              )
            : null,
        slivers: [
          if (data == null)
            SliverToBoxAdapter(
              child: value.hasError
                  ? ErrorState(onRetry: () => retryCollectionsData(ref))
                  : const SkeletonList(),
            )
          else if (!found)
            SliverToBoxAdapter(
              child: EmptyState(
                title: SS10.collectionNotFound,
                actionLabel: SS10.toCollections,
                onAction: () => context.go('/collections'),
              ),
            )
          else if (recipes.isEmpty)
            SliverToBoxAdapter(
              child: EmptyState(
                title: SCommon.nothingYet,
                message: SS10.addFromCatalog,
                actionLabel: SS10.toRecipes,
                onAction: () => context.go('/recipes'),
              ),
            )
          else if (ordering)
            _orderList(collection, recipes)
          else ...[
            SliverList.builder(
              itemCount: recipes.length,
              itemBuilder: (context, i) => Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: CatalogRecipeTile(
                  key: ValueKey(recipes[i].id),
                  recipe: recipes[i],
                ),
              ),
            ),
          ],
        ],
        ),
    );
  }

  Widget _menu(RecipeCollection collection, {required bool canReorder}) =>
      PopupMenuButton<_Action>(
        tooltip: SS10.actions,
        icon: const Icon(Icons.more_horiz_rounded),
        onSelected: (action) {
          switch (action) {
            case _Action.edit:
              showCollectionForm(context, existing: collection);
            case _Action.reorder:
              setState(() => _ordering = true);
            case _Action.delete:
              _delete(collection.id);
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: _Action.edit, child: Text(SS10.edit)),
          PopupMenuItem(
            value: _Action.reorder,
            enabled: canReorder,
            child: const Text(SS10.reorder),
          ),
          const PopupMenuItem(value: _Action.delete, child: Text(SS10.delete)),
        ],
      );

  /// Moves [recipe] to the place of its visible neighbour [target]. The stored
  /// list may also hold ids of deleted recipes, so its index is looked up.
  void _moveTo(RecipeCollection collection, Recipe recipe, Recipe target) {
    final index = collection.recipeIds.indexOf(target.id);
    _guard(
      ScaffoldMessenger.of(context),
      () => _notifier.moveRecipe(collection.id, recipe.id, index),
    );
  }

  Future<void> _remove(RecipeCollection collection, Recipe recipe) async {
    final notifier = _notifier;
    final messenger = ScaffoldMessenger.of(context);
    final id = collection.id;
    final index = collection.recipeIds.indexOf(recipe.id);
    final done =
        await _guard(messenger, () => notifier.removeRecipe(id, recipe.id));
    if (!done) return;
    messenger.showSnackBar(_undoBar(SS10.removed, () async {
      final added =
          await _guard(messenger, () => notifier.addRecipe(id, recipe.id));
      if (!added) return;
      await _guard(
        messenger,
        () => notifier.moveRecipe(id, recipe.id, index),
      );
    }));
  }

  Future<void> _delete(String id) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        scrollable: true,
        title: const Text(SS10.deleteTitle),
        content: const Text(SS10.deleteMessage),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialog, false),
            child: const Text(SS10.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text(SS10.delete),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;

    // Everything the undo needs is taken now: the screen will be gone by then.
    final notifier = _notifier;
    final messenger = ScaffoldMessenger.of(context);
    final all = ref.read(collectionsProvider).value ??
        const <RecipeCollection>[];
    final index = all.indexWhere((c) => c.id == id);
    if (index < 0) return;
    final old = all[index];

    setState(() => _leaving = old);
    final done = await _guard(messenger, () => notifier.delete(id));
    if (!done) {
      if (mounted) setState(() => _leaving = null);
      return;
    }
    if (mounted) {
      context.canPop() ? context.pop() : context.go('/collections');
    }
    messenger.showSnackBar(_undoBar(SS10.deleted, () async {
      String? newId;
      final made = await _guard(messenger, () async {
        final result = await notifier.create(
          old.name,
          color: old.color,
          icon: old.icon,
        );
        newId = result.id;
        return result.error;
      });
      if (!made) return;
      for (final recipeId in old.recipeIds.reversed) {
        final added = await _guard(
          messenger,
          () => notifier.addRecipe(newId!, recipeId),
        );
        if (!added) return;
      }
      await _guard(messenger, () => notifier.move(newId!, index));
    }));
  }

  Widget _orderList(RecipeCollection collection, List<Recipe> recipes) =>
      SliverReorderableList(
        itemCount: recipes.length,
        onReorderItem: (from, to) =>
            _moveTo(collection, recipes[from], recipes[to]),
        proxyDecorator: (child, _, _) =>
            Material(type: MaterialType.transparency, child: child),
        itemBuilder: (context, i) {
          final recipe = recipes[i];
          return Padding(
            key: ValueKey(recipe.id),
            padding: const EdgeInsets.only(bottom: Gap.md),
            child: OCard(
              padding: const EdgeInsets.all(Gap.sm),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    spacing: Gap.sm,
                    children: [
                      ExcludeSemantics(
                        child: RecipePicture(recipe: recipe, size: Gap.minTouch),
                      ),
                      Expanded(
                        child: Text(
                          recipe.title,
                          style: Theme.of(context).textTheme.titleSmall,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      ReorderableDragStartListener(
                        index: i,
                        child: Semantics(
                          label: SS10.drag,
                          child: const SizedBox.square(
                            dimension: Gap.minTouch,
                            child: Icon(Icons.drag_handle_rounded),
                          ),
                        ),
                      ),
                    ],
                  ),
                  Wrap(
                    alignment: WrapAlignment.end,
                    children: [
                      IconButton(
                        tooltip: SS10.moveUp,
                        icon: const Icon(Icons.arrow_upward_rounded),
                        onPressed: i == 0
                            ? null
                            : () =>
                                _moveTo(collection, recipe, recipes[i - 1]),
                      ),
                      IconButton(
                        tooltip: SS10.moveDown,
                        icon: const Icon(Icons.arrow_downward_rounded),
                        onPressed: i == recipes.length - 1
                            ? null
                            : () =>
                                _moveTo(collection, recipe, recipes[i + 1]),
                      ),
                      IconButton(
                        tooltip: SS10.removeFrom,
                        icon: const Icon(Icons.remove_circle_outline_rounded),
                        onPressed: () => _remove(collection, recipe),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      );
}
