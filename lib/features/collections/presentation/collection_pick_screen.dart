import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_r1.dart';
import '../../../core/l10n/s_s10.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../../core/widgets/widgets.dart';
import '../../saved/data/saved_recipes.dart';
import '../data/collections_provider.dart';
import '../domain/recipe_collection.dart';
import 'collection_data.dart';
import 'collection_form_sheet.dart';

/// Puts the recipe [recipeId] into collections; changes apply at once.
class CollectionPickScreen extends ConsumerWidget {
  const CollectionPickScreen({super.key, this.recipeId});

  final String? recipeId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = watchCollectionsData(ref);
    final recipe = value.value?.recipesById[recipeId];
    return OPage(
      title: SR1.collectionPick,
      subtitle: recipe?.title,
      children: [
        AsyncBody<CollectionsData>(
          value: value,
          onRetry: () => retryCollectionsData(ref),
          data: (data) => recipe == null
              ? EmptyState(
                  title: SS10.recipeNotFound,
                  actionLabel: SS10.back,
                  onAction: () => Navigator.canPop(context)
                      ? Navigator.pop(context)
                      : context.go('/'),
                )
              : _rows(context, ref, data, recipe.id),
        ),
      ],
    );
  }

  /// Runs one change and tells the person when it did not happen.
  Future<void> _change(
    BuildContext context,
    Future<CollectionError?> Function() change,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    String? phrase;
    try {
      final error = await change();
      if (error != null) phrase = SS10.error(error);
    } on StorageWriteException {
      phrase = SS10.saveFailed;
    }
    if (phrase != null) {
      messenger.showSnackBar(SnackBar(content: Text(phrase)));
    }
  }

  Widget _rows(
    BuildContext context,
    WidgetRef ref,
    CollectionsData data,
    String id,
  ) {
    final theme = Theme.of(context);
    final notifier = ref.read(collectionsProvider.notifier);

    Widget row({
      required String name,
      required bool checked,
      required ValueChanged<bool> onChanged,
    }) =>
        CheckboxListTile(
          value: checked,
          onChanged: (v) => onChanged(v ?? false),
          title: Text(name, style: theme.textTheme.bodyLarge),
        );

    return OCard(
      padding: const EdgeInsets.symmetric(vertical: Gap.xs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          row(
            name: SS10.savedTitle,
            checked: data.saved.contains(id),
            onChanged: (_) => _change(context, () async {
              await ref.read(savedRecipesProvider.notifier).toggle(id);
              return null;
            }),
          ),
          for (final c in data.collections)
            row(
              name: c.name,
              checked: c.recipeIds.contains(id),
              onChanged: (on) => _change(
                context,
                () => on
                    ? notifier.addRecipe(c.id, id)
                    : notifier.removeRecipe(c.id, id),
              ),
            ),
          // Its own node: otherwise a screen reader reads the whole card by
          // this row's name.
          MergeSemantics(
            child: ListTile(
              trailing: const Icon(Icons.add_rounded),
              title: Text(SS10.newCollection, style: theme.textTheme.bodyLarge),
              onTap: () async {
                final made = await showCollectionForm(context);
                if (made == null || !context.mounted) return;
                await _change(context, () => notifier.addRecipe(made, id));
              },
            ),
          ),
        ],
      ),
    );
  }
}
