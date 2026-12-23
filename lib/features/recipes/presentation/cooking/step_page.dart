import 'package:flutter/material.dart';

import '../../../../core/l10n/s_s5.dart';
import '../../../../core/units/quantity_format.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../planner/domain/cost_calculator.dart';
import '../../domain/ingredient.dart';
import '../../domain/recipe.dart';
import '../../domain/step_ingredients.dart';

/// The amount of one line for the chosen number of portions.
String lineAmount(RecipeIngredient line, Recipe recipe, int portions) =>
    formatQuantity(scaledQuantity(line, recipe, portions), preferred: line.displayUnit);

/// One step in large text with the products it mentions.
class StepPage extends StatelessWidget {
  const StepPage({
    super.key,
    required this.text,
    required this.recipe,
    required this.portions,
    required this.names,
    required this.current,
    required this.onProducts,
  });

  /// The step already rendered for [portions].
  final String text;
  final Recipe recipe;
  final int portions;
  final Map<String, String> names;

  /// Whether this is the step on the screen (not a neighbour during a swipe).
  final bool current;

  /// Opens the list of products.
  final VoidCallback onProducts;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = stepIngredients(text, recipe.ingredients, names);
    return _StepScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            text,
            key: current ? const ValueKey('cook_step_text') : null,
            style: AppText.of(context).cookStep,
          ),
          if (lines.isNotEmpty) ...[
            const SizedBox(height: Gap.sm),
            MergeSemantics(
              child: Semantics(
                button: true,
                child: InkWell(
                  key: current ? const ValueKey('cook_step_products') : null,
                  onTap: onProducts,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: Gap.minTouch),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      heightFactor: 1,
                      child: Text(
                        [
                          for (final line in lines)
                            // The amount never breaks away from its unit.
                            '${names[line.ingredientId]} ${lineAmount(line, recipe, portions).replaceAll(' ', '\u00a0')}',
                        ].join(' · '),
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyLarge?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// Scrollable step text with a visible scrollbar. Owns its controller.
class _StepScroll extends StatefulWidget {
  const _StepScroll({required this.child});

  final Widget child;

  @override
  State<_StepScroll> createState() => _StepScrollState();
}

class _StepScrollState extends State<_StepScroll> {
  final _controller = ScrollController();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scrollbar(
      controller: _controller,
      thumbVisibility: true,
      child: SingleChildScrollView(
        controller: _controller,
        padding: const EdgeInsets.all(Gap.xl),
        child: widget.child,
      ),
    );
  }
}

/// All products of the recipe, for the bottom sheet: those of the current step first.
class IngredientList extends StatelessWidget {
  const IngredientList({
    super.key,
    required this.recipe,
    required this.portions,
    required this.names,
    required this.stepText,
  });

  final Recipe recipe;
  final int portions;
  final Map<String, String> names;

  /// The current step already rendered for [portions].
  final String stepText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final ofStep = stepIngredients(stepText, recipe.ingredients, names);
    final rest = [
      for (final line in recipe.ingredients)
        if (!ofStep.contains(line)) line,
    ];

    Widget heading(String value) => Padding(
          padding: const EdgeInsets.only(top: Gap.sm),
          child: Semantics(
            header: true,
            child: Text(value, style: text.titleSmall?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          ),
        );

    Widget row(RecipeIngredient line) => Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.sm),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: Text(names[line.ingredientId] ?? line.ingredientId, style: text.bodyLarge)),
              const SizedBox(width: Gap.md),
              Expanded(
                child: Text(
                  lineAmount(line, recipe, portions),
                  textAlign: TextAlign.end,
                  style: text.titleMedium,
                ),
              ),
            ],
          ),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (ofStep.isNotEmpty) ...[
          heading(SS5.forStep),
          for (final line in ofStep) row(line),
          if (rest.isNotEmpty) heading(SS5.rest),
        ],
        for (final line in rest) row(line),
      ],
    );
  }
}
