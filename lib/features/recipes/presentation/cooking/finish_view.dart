import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/s_s5.dart';
import '../../../../core/l10n/strings.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../shopping/data/text_sharer.dart';
import '../../domain/cooking.dart';
import '../../domain/ingredient.dart';
import '../../domain/recipe.dart';
import '../../domain/recipe_share_text.dart';
import 'step_page.dart';

/// Shown after the last step: a rating, sharing and the timers still running.
class FinishView extends ConsumerWidget {
  const FinishView({
    super.key,
    required this.recipe,
    required this.portions,
    required this.catalog,
    required this.timers,
    required this.onClose,
  });

  final Recipe recipe;
  final int portions;
  final Map<String, Ingredient> catalog;

  /// The timer cards and notices, the same as under the steps; null without timers.
  final Widget? timers;

  final VoidCallback onClose;

  Future<void> _share(BuildContext context, WidgetRef ref) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = recipeShareText(
      title: recipe.title,
      servings: portions,
      minutes: recipe.minutes,
      ingredients: [
        for (final line in recipe.ingredients)
          '${catalog[line.ingredientId]?.name ?? line.ingredientId}: ${lineAmount(line, recipe, portions)}',
      ],
      steps: [for (final s in recipe.steps) renderStep(s, portions, recipe.servings)],
    );
    final opened = await ref.read(textSharerProvider).share(text);
    if (!opened) messenger.showSnackBar(const SnackBar(content: Text(S.recipeShareCopied)));
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      children: [
        Expanded(
          // Centred in the free space; scrolls when it does not fit.
          child: LayoutBuilder(
            builder: (context, constraints) => SingleChildScrollView(
              padding: const EdgeInsets.all(Gap.lg),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: math.max(0, constraints.maxHeight - Gap.lg * 2)),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(SS5.enjoy, textAlign: TextAlign.center, style: AppText.of(context).screenTitle),
                    if (timers case final cards?) ...[const SizedBox(height: Gap.x2), cards],
                  ],
                ),
              ),
            ),
          ),
        ),
        ActionBar(
          primaryLabel: SS5.close,
          onPrimary: onClose,
          secondaryLabel: SS5.share,
          onSecondary: () => _share(context, ref),
        ),
      ],
    );
  }
}
