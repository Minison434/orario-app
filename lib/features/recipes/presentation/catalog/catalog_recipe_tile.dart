import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/s_own.dart';
import '../../../../core/l10n/s_s3.dart';
import '../../../../core/l10n/strings.dart';
import '../../../../core/storage/safe_prefs.dart';
import '../../../preferences/presentation/dish_warnings.dart';
import '../../../prices/presentation/price_label.dart';
import '../../../saved/data/saved_recipes.dart';
import '../../domain/recipe.dart';
import 'catalog_data.dart';
import 'recipe_list_card.dart';

/// A recipe of the catalog with its price, warnings and bookmark.
class CatalogRecipeTile extends ConsumerWidget {
  const CatalogRecipeTile({super.key, required this.recipe});

  final Recipe recipe;

  Future<void> _toggleSaved(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(savedRecipesProvider.notifier).toggle(recipe.id);
    } on StorageWriteException {
      messenger.showSnackBar(const SnackBar(content: Text(SS3.saveFailed)));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final numbers = ref.watch(catalogNumbersProvider);
    final cost = numbers.cost(recipe);
    final needsFix = ref.watch(ownByIdProvider)[recipe.id]?.needsFix ?? false;
    final saved = ref.watch(savedSetProvider).contains(recipe.id);
    final theme = Theme.of(context);

    return RecipeListCard(
      recipe: recipe,
      servingPrice: cost != null && cost.oldestObservedAt != null ? cost.perServing : null,
      approximate: cost != null && !cost.isComplete,
      demo: cost != null && cost.sourceRefs.length == 1 && cost.sourceRefs.single == demoSource,
      trailing: IconButton(
        key: ValueKey('bookmark_${recipe.id}'),
        tooltip: saved ? S.savedRemove : S.savedAdd,
        icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded),
        onPressed: () => _toggleSaved(context, ref),
      ),
      footer: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          DishWarnings(recipe: recipe),
          if (needsFix)
            Text(
              SOwn.needsFix,
              style: theme.textTheme.bodySmall!.copyWith(color: theme.colorScheme.error),
            ),
        ],
      ),
      hero: true,
      onTap: () => context.push('/recipes/${recipe.id}'),
    );
  }
}
