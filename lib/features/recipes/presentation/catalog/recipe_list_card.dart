import 'package:flutter/material.dart';

import '../../../../core/l10n/s_q1.dart';
import '../../../../core/l10n/s_s3.dart';
import '../../../../core/l10n/s_s4.dart';
import '../../../../core/l10n/strings.dart';
import '../../../../core/money/money.dart';
import '../../../../core/money/money_format.dart';
import '../../../../core/widgets/widgets.dart';
import '../../domain/recipe.dart';
import '../recipe_visual.dart';

/// One recipe in a list: picture, title and one line with time and price. Shared with other screens.
class RecipeListCard extends StatelessWidget {
  const RecipeListCard({
    super.key,
    required this.recipe,
    required this.servingPrice,
    required this.onTap,
    this.trailing,
    this.approximate = false,
    this.demo = false,
    this.footer,
    this.hero = false,
  });

  final Recipe recipe;

  /// Null shows "ціни немає", never zero.
  final Money? servingPrice;
  final VoidCallback? onTap;

  /// The caller's own tail at the right edge, vertically centred.
  final Widget? trailing;

  /// The price is incomplete: it reads "від ...".
  final bool approximate;

  /// A demo price: the line ends with "демо".
  final bool demo;

  /// Goes under the line in the text column (warnings).
  final Widget? footer;

  /// Passed to [RecipePicture].
  final bool hero;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final size = MediaQuery.textScalerOf(context).scale(10) > 15 ? 64.0 : 88.0;
    final price = servingPrice;
    final cost = price == null
        ? SCommon.noPrice
        : (approximate ? SS4.atLeast(price.uahShort) : price.uahShort)
                .replaceFirst(' ${SQ1.uah}', '\u00a0${SQ1.uah}') +
            (demo ? ', ${SS3.demo}' : '');

    final body = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RecipePicture(recipe: recipe, size: size, radius: 12, hero: hero),
        const SizedBox(width: Gap.md),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                recipe.title,
                style: theme.textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: Gap.xs),
              Text(
                '${formatMinutes(recipe.minutes)} · $cost',
                style: theme.textTheme.bodyMedium!
                    .copyWith(color: theme.colorScheme.onSurfaceVariant),
              ),
              ?footer,
            ],
          ),
        ),
      ],
    );

    return OCard(
      onTap: onTap,
      padding: const EdgeInsets.all(Gap.md),
      child: trailing == null
          ? body
          : Row(
              children: [
                Expanded(child: body),
                const SizedBox(width: Gap.sm),
                trailing!,
              ],
            ),
    );
  }
}
