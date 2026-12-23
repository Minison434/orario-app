import 'package:flutter/material.dart';

import '../../../../core/l10n/s_s3.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/recipe.dart';
import '../../domain/recipe_sort.dart';
import '../category_labels.dart';
import '../cover/dish_cover.dart';

/// One row of the main categories with a tile for the rest; expanded, a grid of
/// all categories that have recipes.
class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    super.key,
    required this.recipes,
    required this.expanded,
    required this.onToggle,
    required this.onSelected,
  });

  static const _featured = [
    RecipeCategory.breakfast,
    RecipeCategory.soups,
    RecipeCategory.salads,
    RecipeCategory.home,
  ];

  final List<Recipe> recipes;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<RecipeCategory> onSelected;

  @override
  Widget build(BuildContext context) {
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;
    return LayoutBuilder(
      builder: (context, box) =>
          expanded ? _grid(box.maxWidth, textScale) : _row(box.maxWidth, textScale),
    );
  }

  /// The tiles of the categories that have recipes. Covers are taken from the end
  /// of a category, so they differ from the first cards of the list, and no
  /// recipe is used twice.
  List<Widget> _tiles(List<RecipeCategory> categories) {
    final used = <String>{};
    final tiles = <Widget>[];
    for (final c in categories) {
      final list = filterByCategory(recipes, c);
      if (list.isEmpty) continue;
      final cover = list.reversed.firstWhere((r) => !used.contains(r.id), orElse: () => list.last);
      used.add(cover.id);
      tiles.add(_Tile(
        picture: DishCover(recipe: cover),
        label: categoryLabel(c),
        onTap: () => onSelected(c),
      ));
    }
    return tiles;
  }

  Widget _row(double width, double textScale) {
    final tiles = _tiles(_featured);
    final all = _Tile(
      key: const ValueKey('all_categories'),
      picture: const Icon(Icons.grid_view_rounded),
      label: SS3.all,
      onTap: onToggle,
    );

    // Too narrow for five: the categories scroll, the tile of the rest stays.
    if (width / 5 < 68 * textScale) {
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final tile in tiles) SizedBox(width: 80 * textScale, child: tile),
                ],
              ),
            ),
          ),
          SizedBox(width: 80 * textScale, child: all),
        ],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final tile in [...tiles, all]) Expanded(child: tile),
      ],
    );
  }

  Widget _grid(double width, double textScale) {
    final tiles = _tiles(RecipeCategory.values);
    final columns = (width / (80 * textScale)).floor().clamp(2, 4);
    return Column(
      children: [
        for (var start = 0; start < tiles.length; start += columns) ...[
          if (start > 0) const SizedBox(height: Gap.sm),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = start; i < start + columns; i++) ...[
                if (i > start) const SizedBox(width: Gap.sm),
                Expanded(child: i < tiles.length ? tiles[i] : const SizedBox.shrink()),
              ],
            ],
          ),
        ],
        TextButton(onPressed: onToggle, child: const Text(SS3.fewer)),
      ],
    );
  }
}

class _Tile extends StatelessWidget {
  const _Tile({super.key, required this.picture, required this.label, required this.onTap});

  final Widget picture;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Semantics(
        button: true,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(Radii.field),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Gap.minTouch),
            child: Padding(
              padding: const EdgeInsets.all(Gap.xs),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(Radii.thumb),
                    child: SizedBox.square(dimension: 44, child: picture),
                  ),
                  const SizedBox(height: Gap.xs),
                  Text(
                    label,
                    style: theme.textTheme.bodySmall,
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
