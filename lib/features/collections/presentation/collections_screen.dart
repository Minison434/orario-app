import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/l10n/s_r1.dart';
import '../../../core/l10n/s_s10.dart';
import '../../../core/widgets/widgets.dart';
import '../../recipes/domain/recipe.dart';
import 'collection_data.dart';
import 'collection_form_sheet.dart';
import 'collection_look.dart';
import 'collection_mosaic.dart';

/// The list of collections; "Хочу приготувати" always comes first.
class CollectionsScreen extends ConsumerWidget {
  const CollectionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final value = watchCollectionsData(ref);
    return OPage.slivers(
      title: SR1.collections,
      slivers: [
        if (value.hasValue)
          ..._content(context, value.requireValue)
        else
          SliverToBoxAdapter(
            child: value.hasError
                ? ErrorState(onRetry: () => retryCollectionsData(ref))
                : const SkeletonList(),
          ),
      ],
    );
  }

  List<Widget> _content(BuildContext context, CollectionsData data) {
    final media = MediaQuery.of(context);
    final single =
        media.textScaler.scale(10) > 15 && media.size.width < 400;
    final columns = single ? 1 : 2;
    final empty = data.collections.isEmpty;

    final tiles = <Widget>[
      _CollectionTile(
        name: SS10.savedTitle,
        recipes: existingRecipes(data.recipesById, data.saved),
        color: savedCollectionColor,
        icon: Icons.favorite_rounded,
        onTap: () => context.push('/collections/saved'),
      ),
      if (!empty) const _NewTile(),
      for (final c in data.collections)
        _CollectionTile(
          name: c.name,
          recipes: existingRecipes(data.recipesById, c.recipeIds),
          color: c.color,
          icon: collectionIcon(c.icon),
          onTap: () => context.push('/collections/${c.id}'),
        ),
    ];

    return [
      SliverList.builder(
        itemCount: (tiles.length + columns - 1) ~/ columns,
        itemBuilder: (context, row) => Padding(
          padding: const EdgeInsets.only(bottom: Gap.md),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Gap.md,
              children: [
                for (var i = row * columns; i < (row + 1) * columns; i++)
                  Expanded(
                    child:
                        i < tiles.length ? tiles[i] : const SizedBox.shrink(),
                  ),
              ],
            ),
          ),
        ),
      ),
      if (empty)
        SliverToBoxAdapter(
          child: EmptyState(
            title: SS10.emptyTitle,
            message: SS10.emptyMessage,
            actionLabel: SS10.newCollection,
            onAction: () => showCollectionForm(context),
          ),
        ),
    ];
  }
}

class _CollectionTile extends StatelessWidget {
  const _CollectionTile({
    required this.name,
    required this.recipes,
    required this.color,
    required this.icon,
    required this.onTap,
  });

  final String name;
  final List<Recipe> recipes;
  final int color;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Gap.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          CollectionMosaic(recipes: recipes, color: color, icon: icon),
          const SizedBox(height: Gap.sm),
          Text(name, style: theme.textTheme.titleSmall),
          const SizedBox(height: Gap.xs),
          Text(
            SS10.recipeCount(recipes.length),
            style: theme.textTheme.bodySmall!
                .copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _NewTile extends StatelessWidget {
  const _NewTile();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return OCard(
      variant: OCardVariant.sunken,
      onTap: () => showCollectionForm(context),
      padding: const EdgeInsets.all(Gap.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const AspectRatio(
            aspectRatio: 4 / 3,
            child: Center(child: Icon(Icons.add_rounded, size: Gap.x4)),
          ),
          const SizedBox(height: Gap.sm),
          Text(
            SS10.newCollection,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleSmall,
          ),
        ],
      ),
    );
  }
}
