import 'package:flutter/material.dart';

import '../../../core/widgets/widgets.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/presentation/recipe_visual.dart';
import 'collection_look.dart';

/// The picture of a collection made of the covers of its dishes. [recipes] are
/// existing recipes only; with none the colour and the icon are shown.
class CollectionMosaic extends StatelessWidget {
  const CollectionMosaic({
    super.key,
    required this.recipes,
    required this.color,
    required this.icon,
  });

  final List<Recipe> recipes;

  /// Stored colour index of the collection.
  final int color;
  final IconData icon;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.thumb),
            child: _content(context),
          ),
        ),
      );

  Widget _content(BuildContext context) {
    Widget dish(int i) => RecipePicture(
          recipe: recipes[i],
          height: double.infinity,
          radius: 0,
        );
    Widget row(List<Widget> parts) => _split(Axis.horizontal, parts);
    Widget column(List<Widget> parts) => _split(Axis.vertical, parts);

    return switch (recipes.length) {
      0 => ColoredBox(
          color: collectionColor(color, Theme.of(context).brightness),
          child: Center(
            child: Icon(
              icon,
              size: Gap.x4,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      1 => SizedBox.expand(child: dish(0)),
      2 => row([dish(0), dish(1)]),
      3 => row([dish(0), column([dish(1), dish(2)])]),
      _ => column([row([dish(0), dish(1)]), row([dish(2), dish(3)])]),
    };
  }

  static Widget _split(Axis axis, List<Widget> parts) => Flex(
        direction: axis,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Gap.xs,
        children: [for (final part in parts) Expanded(child: part)],
      );
}
