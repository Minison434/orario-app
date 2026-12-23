import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s6.dart';
import '../../../core/l10n/s_s9b.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/widgets/widgets.dart';
import '../../shopping/data/pantry_provider.dart';
import '../../shopping/presentation/pantry_section.dart';
import '../data/preferences_providers.dart';
import '../domain/food_preferences.dart';
import 'food_labels.dart';
import 'save_guard.dart';

/// "Харчування": goal, meals per day, avoided foods and kitchen equipment.
/// Every change is saved at once, on the device.
class FoodPreferencesScreen extends ConsumerWidget {
  const FoodPreferencesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stored = ref.watch(foodPreferencesProvider);
    final prefs = ref.watch(foodPreferencesValueProvider);
    final notifier = ref.read(foodPreferencesProvider.notifier);
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final scheme = theme.colorScheme;
    final muted = text.bodySmall?.copyWith(color: scheme.onSurfaceVariant);
    final loading = !stored.hasValue && !stored.hasError;
    final pantry = ref.watch(pantryIdsProvider);
    final pantryState = ref.watch(pantryProvider);
    final pantryLoaded = pantryState.hasValue || pantryState.hasError;

    void save(FoodPreferences value) => trySave(context, () => notifier.save(value));

    List<Widget> section(String title, {String? hint}) => [
          const SizedBox(height: Gap.xl),
          SectionHeader(title),
          if (hint != null) Text(hint, style: muted),
          const SizedBox(height: Gap.sm),
        ];

    Widget goal(DietGoal g) {
      final selected = prefs.goal == g;
      return Semantics(
        selected: selected,
        inMutuallyExclusiveGroup: true,
        child: InkWell(
          key: ValueKey('goal_${g.name}'),
          onTap: () => save(prefs.copyWith(goal: g)),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: Gap.minTouch),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: Gap.md),
              child: Row(
                children: [
                  Icon(
                    selected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_unchecked_rounded,
                    color: selected ? scheme.primary : scheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: Gap.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(goalLabel(g), style: text.titleMedium),
                        if (selected) Text(goalHint(g), style: muted),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // A folded row whose title says what is chosen inside.
    Widget fold(String id, String title, String hint, List<Widget> chips) => ExpansionTile(
          key: PageStorageKey<String>(id),
          title: Text(title, style: text.titleMedium),
          tilePadding: EdgeInsets.zero,
          childrenPadding: const EdgeInsets.only(bottom: Gap.sm),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          shape: const Border(),
          collapsedShape: const Border(),
          textColor: scheme.onSurface,
          children: [
            SizedBox(width: double.infinity, child: Text(hint, style: muted)),
            const SizedBox(height: Gap.sm),
            Wrap(spacing: Gap.sm, runSpacing: 0, children: chips),
          ],
        );

    final allergens = [
      for (final a in Allergen.values)
        if (prefs.allergens.contains(a)) allergenLabel(a),
    ];
    // The stove is always there and counts too.
    final owned = Equipment.values.where(prefs.equipment.contains).length;
    final equipment = owned == Equipment.values.length
        ? SS9b.allEquipmentOn
        : SS9b.countOf(owned + 1, Equipment.values.length + 1);

    // Side by side the two labels would break inside words on a narrow screen.
    final narrow = MediaQuery.sizeOf(context).width <
        MediaQuery.textScalerOf(context).scale(360);

    return OPage(
      title: S.foodPrefsTitle,
      actions: [
        IconButton(
          tooltip: S.foodPrefsReset,
          icon: const Icon(Icons.restart_alt_rounded),
          onPressed: loading ? null : () => trySave(context, notifier.clear),
        ),
      ],
      children: loading
          ? const [SkeletonList()]
          : [
              if (stored.hasError) ...[
                Text(SS9b.readFailed, style: text.bodyMedium?.copyWith(color: scheme.error)),
                const SizedBox(height: Gap.sm),
              ],
              ...section(S.foodGoalTitle, hint: SS9b.goalAdultsOnly),
              for (final g in DietGoal.values) goal(g),
              ...section(S.foodMealsTitle),
              SegmentedButton<int>(
                key: const ValueKey('meals'),
                direction: narrow ? Axis.vertical : Axis.horizontal,
                segments: const [
                  ButtonSegment(value: 2, label: Text(S.foodMealsTwo)),
                  ButtonSegment(value: 3, label: Text(S.foodMealsThree)),
                ],
                selected: {prefs.mainMeals},
                onSelectionChanged: (v) => save(prefs.copyWith(mainMeals: v.first)),
              ),
              const SizedBox(height: Gap.sm),
              SwitchListTile(
                key: const ValueKey('snacks'),
                contentPadding: EdgeInsets.zero,
                title: const Text(S.foodSnacks),
                value: prefs.snacks,
                onChanged: (v) => save(prefs.copyWith(snacks: v)),
              ),
              const SizedBox(height: Gap.xl),
              fold(
                'allergens',
                SS9b.allergensLine(
                    allergens.isEmpty ? SS9b.noAllergens : allergens.join(', ')),
                S.foodAllergensHint,
                [
                  for (final a in Allergen.values)
                    FilterChip(
                      key: ValueKey('allergen_${a.name}'),
                      label: Text(allergenLabel(a)),
                      showCheckmark: true,
                      selected: prefs.allergens.contains(a),
                      onSelected: (on) => save(prefs.copyWith(
                        allergens:
                            on ? {...prefs.allergens, a} : ({...prefs.allergens}..remove(a)),
                      )),
                    ),
                ],
              ),
              fold(
                'equipment',
                SS9b.equipmentLine(equipment),
                S.foodEquipmentHint,
                [
                  const FilterChip(
                    label: Text(S.foodStove),
                    showCheckmark: true,
                    selected: true,
                    onSelected: null,
                  ),
                  for (final e in Equipment.values)
                    FilterChip(
                      key: ValueKey('equipment_${e.name}'),
                      label: Text(equipmentLabel(e)),
                      showCheckmark: true,
                      selected: prefs.equipment.contains(e),
                      onSelected: (on) => save(prefs.copyWith(
                        equipment:
                            on ? {...prefs.equipment, e} : ({...prefs.equipment}..remove(e)),
                      )),
                    ),
                ],
              ),
              if (pantryLoaded)
                InkWell(
                  key: const ValueKey('pantry_row'),
                  onTap: () => showPantrySheet(context),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: Gap.minTouch),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(SS6.pantryBlock(pantry.length), style: text.titleMedium),
                        ),
                        const Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),
                ),
              const SizedBox(height: Gap.xl),
              Text(SS9b.guideNote, style: muted),
            ],
    );
  }
}
