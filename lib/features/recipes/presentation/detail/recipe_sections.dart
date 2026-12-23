import 'package:flutter/material.dart';

import '../../../../core/l10n/s_s4.dart';
import '../../../../core/l10n/strings.dart';
import '../../../../core/ui/motion.dart';
import '../../../../core/units/quantity_format.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../planner/domain/cost_calculator.dart';
import '../../domain/cooking.dart';
import '../../domain/ingredient.dart';
import '../../domain/recipe.dart';
import '../../domain/storage.dart';
import '../../../../core/l10n/s_q1.dart';

/// Quantity of a line as the screen shows it; the shopping list and the shared
/// text use the same.
String lineQuantity(RecipeIngredient line, Recipe recipe, int portions) =>
    formatQuantity(scaledQuantity(line, recipe, portions), preferred: line.displayUnit);

/// "Заготовка": how long the dish keeps; the advice opens on a tap.
class StorageNote extends StatefulWidget {
  const StorageNote({super.key, required this.storage});

  final Storage storage;

  @override
  State<StorageNote> createState() => _StorageNoteState();
}

class _StorageNoteState extends State<StorageNote> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurfaceVariant;
    final storage = widget.storage;
    final parts = [
      S.prepFridge(upToDaysText(storage.fridgeDays)),
      if (storage.freezerDays != null) S.prepFreezer(monthsText(storage.freezerDays!)),
    ];
    return Semantics(
      container: true,
      button: true,
      expanded: _open,
      child: InkWell(
        onTap: () => setState(() => _open = !_open),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: Gap.minTouch),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.sm),
            child: SoftSize(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.ac_unit_rounded, size: 20, color: ink),
                  const SizedBox(width: Gap.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${S.prepTitle}: ${parts.join(', ')}',
                          maxLines: _open ? null : 1,
                          overflow: _open ? null : TextOverflow.ellipsis,
                          style: theme.textTheme.bodyMedium?.copyWith(color: ink),
                        ),
                        if (_open) ...[
                          const SizedBox(height: Gap.xs),
                          Text(S.prepNote, style: theme.textTheme.bodySmall?.copyWith(color: ink)),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: Gap.sm),
                  Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 20, color: ink),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Ingredients: the first [_visibleIngredients] rows, the rest after "show more".
const _visibleIngredients = 5;

class IngredientsSection extends StatefulWidget {
  const IngredientsSection({
    super.key,
    required this.recipe,
    required this.names,
    required this.portions,
    required this.onToShopping,
  });

  final Recipe recipe;
  final Map<String, String> names;
  final int portions;
  final VoidCallback onToShopping;

  @override
  State<IngredientsSection> createState() => _IngredientsSectionState();
}

class _IngredientsSectionState extends State<IngredientsSection> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final lines = widget.recipe.ingredients;
    final shown = _all ? lines : lines.take(_visibleIngredients).toList();
    final hidden = lines.length - shown.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: Gap.sm,
          children: [
            Text(S.ingredients, style: theme.textTheme.titleLarge),
            TextButton(onPressed: widget.onToShopping, child: const Text(SS4.toShopping)),
          ],
        ),
        const SizedBox(height: Gap.sm),
        SoftSize(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final line in shown)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: Gap.sm),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(widget.names[line.ingredientId] ?? line.ingredientId)),
                      const SizedBox(width: Gap.sm),
                      Expanded(
                        child: Text(
                          lineQuantity(line, widget.recipe, widget.portions),
                          textAlign: TextAlign.end,
                          style: theme.textTheme.titleSmall
                              ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
                        ),
                      ),
                    ],
                  ),
                ),
              if (lines.length > _visibleIngredients)
                TextButton.icon(
                  onPressed: () => setState(() => _all = !_all),
                  icon: Icon(_all ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 20),
                  label: Text(_all ? S.showFewer : S.showMore(hidden)),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// The header, the vessels and the numbered steps.
class StepsSection extends StatelessWidget {
  const StepsSection({super.key, required this.recipe, required this.portions});

  final Recipe recipe;
  final int portions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final numberWidth = MediaQuery.textScalerOf(context).scale(24);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(S.steps, style: theme.textTheme.titleLarge),
        if (recipe.vessels.isNotEmpty) ...[
          const SizedBox(height: Gap.sm),
          _VesselLine(vessels: recipe.vessels, portions: portions, servings: recipe.servings),
        ],
        const SizedBox(height: Gap.sm),
        for (final (i, step) in recipe.steps.indexed)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: Gap.sm),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: numberWidth,
                  child: Padding(
                    padding: const EdgeInsets.only(top: Gap.xs / 2),
                    child: Text('${i + 1}', style: theme.textTheme.titleMedium?.copyWith(color: scheme.primary)),
                  ),
                ),
                const SizedBox(width: Gap.sm),
                Expanded(
                  child: Text(renderStep(step, portions, recipe.servings), style: theme.textTheme.bodyLarge),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// "Посуд: каструля 3 л, сковорода 28 см", all of it sized for the chosen portions.
class _VesselLine extends StatelessWidget {
  const _VesselLine({required this.vessels, required this.portions, required this.servings});

  final List<Vessel> vessels;
  final int portions;
  final int servings;

  String _one(Vessel vessel) {
    final fit = vessel.scaled(portions, servings);
    final kind = switch (vessel.kind) {
      VesselKind.pot => S.vesselPot,
      VesselKind.pan => S.vesselPan,
      VesselKind.dish => S.vesselDish,
      VesselKind.bowl => S.vesselBowl,
      VesselKind.tray => S.vesselTray,
    };
    if (vessel.kind == VesselKind.tray) return kind;
    final size = vessel.kind == VesselKind.pan ? SQ1.cm(fit.size.round()) : SQ1.liters(formatSize(fit.size));
    return S.vesselLine(kind, size, fit.count);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ink = theme.colorScheme.onSurfaceVariant;
    // The first name keeps its capital, the others are lower case after the comma.
    final parts = [for (final (i, v) in vessels.indexed) i == 0 ? _one(v) : _one(v).toLowerCase()];
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(Icons.soup_kitchen_rounded, size: 20, color: ink),
        const SizedBox(width: Gap.sm),
        Flexible(
          child: Text('${S.vesselLabel}: ${parts.join(', ')}', style: theme.textTheme.bodyMedium?.copyWith(color: ink)),
        ),
      ],
    );
  }
}
