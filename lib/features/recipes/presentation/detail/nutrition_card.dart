import 'package:flutter/material.dart';

import '../../../../core/l10n/s_n1.dart';
import '../../../../core/l10n/s_s4.dart';
import '../../../../core/l10n/strings.dart';
import '../../../../core/money/money_format.dart';
import '../../../../core/ui/motion.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../nutrition/domain/nutrition_calculator.dart';
import '../../domain/recipe.dart';

/// Calories and macros: one line per portion, the rest after a tap. Missing
/// data makes the numbers lower bounds, and they are worded so.
class NutritionCard extends StatefulWidget {
  const NutritionCard({super.key, required this.recipe, required this.nutrition});

  final Recipe recipe;
  final RecipeNutrition nutrition;

  @override
  State<NutritionCard> createState() => _NutritionCardState();
}

class _NutritionCardState extends State<NutritionCard> {
  bool _open = false;
  bool _per100 = false;

  RecipeNutrition get _n => widget.nutrition;

  /// No line has energy data: there is no number to show at all.
  bool get _noKcal => widget.recipe.ingredients.every((l) => _n.missingIngredientIds.contains(l.ingredientId));

  String _kcal(int value) => _n.isComplete ? S.kcalApprox(value) : SS4.atLeast('${groupedInt(value)} ${SS4.kcal}');

  String _grams(double value) {
    final text = SS4.grams('${value.round()}');
    return _n.hasCompleteMacros ? text : SS4.atLeast(text);
  }

  String get _collapsedLine {
    final macros = _n.perServingMacros;
    if (_noKcal && macros == null) return SS4.noData;
    return [
      _noKcal ? '${SS4.kcal}: ${SS4.noData}' : _kcal(_n.perServingKcal),
      if (macros == null)
        SS4.noData
      else ...[
        '${SS4.protein} ${_grams(macros.protein)}',
        '${SS4.fat} ${_grams(macros.fat)}',
        '${SS4.carbs} ${_grams(macros.carbs)}',
      ],
      // A line may break between the parts, never inside one.
    ].map((part) => part.replaceAll(' ', '\u00a0')).join(' · ');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SoftSize(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            container: true,
            button: true,
            expanded: _open,
            child: InkWell(
              key: const ValueKey('nutrition_details'),
              onTap: () => setState(() => _open = !_open),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: Gap.minTouch),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  child: Row(
                    children: [
                      // Open, the numbers are listed below: the summary would repeat them.
                      Expanded(
                        child: _open
                            ? Text(SS4.nutrition, style: theme.textTheme.titleSmall)
                            : Text(_collapsedLine, style: theme.textTheme.bodyMedium),
                      ),
                      const SizedBox(width: Gap.sm),
                      Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 24),
                    ],
                  ),
                ),
              ),
            ),
          ),
          if (_open) _details(context),
        ],
      ),
    );
  }

  Widget _details(BuildContext context) {
    final theme = Theme.of(context);
    final quiet = theme.textTheme.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final noWeight = _per100 && _n.per100gKcal == null;
    final kcal = _per100 ? _n.per100gKcal : _n.perServingKcal;
    final macros = _per100 ? _n.per100gMacros : _n.perServingMacros;
    final incomplete = !_n.isComplete || (_n.totalMacros != null && !_n.hasCompleteMacros);

    Widget value(String label, String text) => Padding(
          padding: const EdgeInsets.symmetric(vertical: Gap.xs),
          child: Row(
            children: [
              Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
              const SizedBox(width: Gap.sm),
              Expanded(child: Text(text, textAlign: TextAlign.end, style: theme.textTheme.titleSmall)),
            ],
          ),
        );

    Widget macro(String label, double? grams) => value(label, grams == null ? SS4.noData : _grams(grams));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ChipRow<bool>(
          items: const [
            ChipItem(value: false, label: SS4.perPortion),
            ChipItem(value: true, label: SS4.per100g),
          ],
          selected: {_per100},
          onTap: (v) => setState(() => _per100 = v),
        ),
        const SizedBox(height: Gap.sm),
        if (noWeight)
          Text(SS4.noWeight, style: theme.textTheme.bodyMedium)
        else ...[
          value(SS4.kcal, _noKcal || kcal == null ? SS4.noData : _kcal(kcal)),
          macro(SS4.protein, macros?.protein),
          macro(SS4.fat, macros?.fat),
          macro(SS4.carbs, macros?.carbs),
          if (_per100) Text(SN1.per100gNote, style: quiet),
        ],
        if (incomplete) ...[
          const SizedBox(height: Gap.sm),
          Text(SS4.lowerBound, style: quiet),
        ],
        if (!_noKcal) ...[
          const SizedBox(height: Gap.sm),
          Text('${S.kcalTotal}: ${_kcal(_n.totalKcal)}', style: theme.textTheme.bodyMedium),
        ],
        const SizedBox(height: Gap.sm),
        Text(SS4.approxNote, style: quiet),
      ],
    );
  }
}
