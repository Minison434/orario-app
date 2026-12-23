import 'package:flutter/material.dart';

import '../../../../core/l10n/s_s4.dart';
import '../../../../core/l10n/strings.dart';
import '../../../../core/money/money_format.dart';
import '../../../../core/ui/motion.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../planner/domain/cost_calculator.dart';
import '../../../prices/presentation/price_label.dart';
import '../../domain/ingredient.dart';
import '../../domain/recipe.dart';

/// Price per serving and the portions stepper. Totals and ingredient prices
/// wait behind "details".
class MoneyCard extends StatefulWidget {
  const MoneyCard({
    super.key,
    required this.recipe,
    required this.names,
    required this.portions,
    required this.onPortions,
    required this.calculator,
    required this.cityId,
    required this.approximate,
  });

  final Recipe recipe;
  final Map<String, String> names;
  final int portions;
  final ValueChanged<int> onPortions;
  final CostCalculator calculator;
  final String cityId;
  final bool approximate;

  @override
  State<MoneyCard> createState() => _MoneyCardState();
}

class _MoneyCardState extends State<MoneyCard> {
  bool _open = false;

  DishCost _cost(Recipe recipe) =>
      widget.calculator.dishCost(recipe, portions: widget.portions, cityId: widget.cityId);

  /// Cost of one line alone; null when it has no price.
  DishCost? _lineCost(RecipeIngredient line) {
    final recipe = widget.recipe;
    final cost = _cost(Recipe(
      id: recipe.id,
      title: recipe.title,
      servings: recipe.servings,
      minutes: recipe.minutes,
      ingredients: [line],
      steps: const [],
    ));
    return cost.oldestObservedAt == null ? null : cost;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final cost = _cost(widget.recipe);
    // No date means that no ingredient has a price: never show that as zero.
    final hasPrice = cost.oldestObservedAt != null;
    final note = !hasPrice
        ? ''
        : [
            if (!cost.isComplete) S.incompletePrice,
            priceLabel(cost, approximate: widget.approximate),
          ].where((s) => s.isNotEmpty).join(', ');

    return SoftSize(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: Gap.md,
              runSpacing: Gap.sm,
              children: [
                if (hasPrice)
                  PriceTag.text(cost.isComplete
                      ? '${cost.perServing.uahShort} ${S.perServing}'
                      : '${SS4.atLeast(cost.perServing.uahShort)} ${S.perServing}')
                else
                  const PriceTag(null),
                QtyStepper(
                  value: widget.portions,
                  min: 1,
                  max: widget.portions > 20 ? widget.portions : 20,
                  onChanged: widget.onPortions,
                  format: servingsText,
                  semanticsLabel: SS4.portions,
                ),
              ],
            ),
          ),
          // One row: the note (or "more info" when there is none) and the chevron.
          // No price means nothing to explain, so no row.
          if (hasPrice)
          Semantics(
            container: true,
            button: true,
            expanded: _open,
            label: note.isEmpty ? S.moreInfo : '$note, ${S.moreInfo}',
            child: InkWell(
              key: const ValueKey('price_details'),
              onTap: () => setState(() => _open = !_open),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Gap.minTouch),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  child: Row(
                    children: [
                      Expanded(child: Text(note.isEmpty ? S.moreInfo : note, style: quiet)),
                      const SizedBox(width: Gap.sm),
                      Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_open) ...[
            if (hasPrice) ...[
              Text(SS4.wholeDish(cost.totalUsed.uah), style: theme.textTheme.titleSmall),
              const SizedBox(height: Gap.xs),
            ],
            for (final line in widget.recipe.ingredients)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: Gap.xs),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(widget.names[line.ingredientId] ?? line.ingredientId, style: quiet)),
                    const SizedBox(width: Gap.sm),
                    Expanded(
                      child: Text(
                        _lineCost(line)?.totalUsed.uah ?? SCommon.noPrice,
                        textAlign: TextAlign.end,
                        style: quiet?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}
