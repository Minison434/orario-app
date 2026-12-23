import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s4.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../data/preferences_providers.dart';
import '../domain/recipe_fit.dart';
import 'food_labels.dart';

/// Why a dish does not fit the person's food settings: the allergens it may
/// contain and the equipment it needs. A dish with unverified allergens (see
/// [allergensUnverified]) also says so. Nothing is shown when it fits.
class DishWarnings extends ConsumerWidget {
  const DishWarnings({super.key, required this.recipe, this.detailed = false});

  final Recipe recipe;

  /// A warning plate for the recipe page; the note about unchecked allergens is
  /// then shown even when the person avoids none.
  final bool detailed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ingredients = ref.watch(seedDataProvider).value?.ingredients;
    if (ingredients == null) return const SizedBox.shrink();
    final prefs = ref.watch(foodPreferencesValueProvider);
    final allergens = avoidedIn(recipe, ingredients, prefs);
    final equipment = missingEquipment(recipe, prefs);
    final unchecked =
        (detailed || prefs.allergens.isNotEmpty) && allergensUnverified(recipe, ingredients);
    final note = recipe.hasUnreadLines ? SS4.allergensUnreadLines : SS4.allergensUnchecked;
    if (allergens.isEmpty && equipment.isEmpty && !unchecked) return const SizedBox.shrink();

    final mayContain = allergens.isEmpty ? null : S.mayContain(allergens.map(allergenLabel).join(', '));
    final needs = equipment.isEmpty ? null : S.needsEquipment(equipment.map(equipmentLabel).join(', '));
    if (detailed) return _plate(context, mayContain, needs, unchecked ? note : null);

    final scheme = Theme.of(context).colorScheme;
    final style = Theme.of(context).textTheme.bodySmall;
    Widget alert(String text) => Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.warning_amber_rounded, size: 16, color: scheme.error),
            const SizedBox(width: 4),
            Expanded(
              child: Text(text, style: style?.copyWith(color: scheme.error, fontWeight: FontWeight.w600)),
            ),
          ],
        );
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (mayContain != null) alert(mayContain),
          if (unchecked) alert(note),
          if (needs != null) Text(needs, style: style?.copyWith(color: scheme.onSurfaceVariant)),
        ],
      ),
    );
  }

  Widget _plate(BuildContext context, String? mayContain, String? needs, String? unchecked) {
    final colors = AppColors.of(context);
    final text = Theme.of(context).textTheme;
    final strong = text.titleSmall?.copyWith(color: colors.onWarnContainer);
    return Padding(
      padding: const EdgeInsets.only(top: Gap.md),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.warnContainer,
          borderRadius: BorderRadius.circular(Radii.card),
        ),
        child: Padding(
          padding: const EdgeInsets.all(Gap.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.warning_amber_rounded, size: 24, color: colors.onWarnContainer),
              const SizedBox(width: Gap.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (mayContain != null) Text(mayContain, style: strong),
                    if (unchecked != null) Text(unchecked, style: strong),
                    if (needs != null) Text(needs, style: text.bodyMedium?.copyWith(color: colors.onWarnContainer)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
