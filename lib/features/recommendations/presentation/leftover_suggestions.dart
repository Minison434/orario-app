import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s6.dart';
import '../../../core/l10n/strings.dart';
import '../../family_group/data/data_scope.dart';
import '../../../core/money/money_format.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../../core/units/quantity_format.dart';
import '../../../core/widgets/widgets.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/copy_week.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/domain/shareable_recipe.dart';
import '../../planner/presentation/date_labels.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/presentation/recipe_visual.dart';
import '../data/recommendation_providers.dart';
import '../domain/leftover_recommender.dart';

/// "What else to cook from leftovers": dishes that fit what remains after
/// the planned shopping, with a button to add them to the plan. One row until
/// asked for.
class LeftoverSuggestions extends ConsumerStatefulWidget {
  const LeftoverSuggestions({super.key});

  @override
  ConsumerState<LeftoverSuggestions> createState() => _LeftoverSuggestionsState();
}

class _LeftoverSuggestionsState extends ConsumerState<LeftoverSuggestions> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final suggestions = ref.watch(recommendationsProvider).take(maxLeftoverSuggestions).toList();
    if (suggestions.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final text = theme.textTheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          container: true,
          button: true,
          expanded: _open,
          child: InkWell(
            key: const ValueKey('leftovers_toggle'),
            onTap: () => setState(() => _open = !_open),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: Gap.minTouch),
              child: Row(
                children: [
                  Expanded(
                    child: Text('${S.fromLeftovers} · ${suggestions.length}', style: text.titleMedium),
                  ),
                  Icon(_open ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                ],
              ),
            ),
          ),
        ),
        if (_open) ...[
          Text(
            S.fromLeftoversHint,
            style: text.bodySmall?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
          for (final s in suggestions) ...[
            const SizedBox(height: Gap.md),
            _SuggestionRow(key: ValueKey('leftover_${s.recipe.id}'), suggestion: s),
          ],
        ],
      ],
    );
  }
}

class _SuggestionRow extends ConsumerWidget {
  const _SuggestionRow({super.key, required this.suggestion});

  final Suggestion suggestion;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final text = Theme.of(context).textTheme;
    final ingredients = ref.watch(seedDataProvider).value?.ingredients;
    final names = {
      if (ingredients != null)
        for (final i in ingredients.values) i.id: i.name,
    };
    final s = suggestion;
    final today = ref.watch(todayProvider);

    final status = s.isFull
        ? S.coversPortions(s.portions)
        : '${S.missingLabel}: ${s.missing.map((m) => '${names[m.ingredientId] ?? m.ingredientId} (${formatQuantity(m.shortfall)})').join(', ')}';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            RecipePicture(recipe: s.recipe, size: 56),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.recipe.title, style: text.titleSmall),
                  const SizedBox(height: Gap.xs),
                  Text(status, style: text.bodyMedium),
                  if (s.useBy != null) ...[
                    const SizedBox(height: Gap.xs),
                    Text(
                      s.spoilsSoon(today)
                          ? S.useBySoon(dayMonth(s.useBy!))
                          : S.useByDate(dayMonth(s.useBy!)),
                      style: text.bodySmall?.copyWith(
                        color: s.spoilsSoon(today) ? Theme.of(context).colorScheme.error : null,
                        fontWeight: s.spoilsSoon(today) ? FontWeight.w700 : null,
                      ),
                    ),
                  ],
                  if (!s.isFull) Text('${S.extraBuy} ≈ ${s.extraCost.uahShort}', style: text.bodySmall),
                ],
              ),
            ),
          ],
        ),
        if (ref.watch(canEditPlanProvider))
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              icon: const Icon(Icons.add_rounded),
              label: const Text(S.addToPlan),
              onPressed: () => _addToPlan(context, ref),
            ),
          ),
      ],
    );
  }

  Future<void> _addToPlan(BuildContext context, WidgetRef ref) async {
    // The card disappears once its dish is planned, so keep the messenger
    // instead of relying on this widget staying mounted.
    final messenger = ScaffoldMessenger.of(context);
    final planNotifier = ref.read(mealPlanProvider.notifier);
    // Any day from today until the leftovers spoil (not only the open basket).
    final today = ref.read(todayProvider);
    final first = today;
    final useBy = suggestion.useBy;
    final last = useBy != null && !useBy.isBefore(first) ? useBy : first.add(const Duration(days: 30));
    final anchor = ref.read(plannerViewProvider).anchor;
    final initial = !anchor.isBefore(first) && !anchor.isAfter(last) ? anchor : first;

    final date = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: first,
      lastDate: last,
      helpText: useBy == null ? null : S.useByDate(dayMonth(useBy)),
    );
    if (date == null || !context.mounted) return;

    final meal = await showOSheetBuilder<MealType>(
      context,
      // Pop the sheet's own navigator context, not the card's.
      (sheetContext) => OSheet(
        title: S.pickMeal,
        child: Column(
          children: [
            for (final m in MealType.values)
              ListTile(
                title: Text(mealLabel(m)),
                onTap: () => Navigator.of(sheetContext).pop(m),
              ),
          ],
        ),
      ),
      useRootNavigator: true,
    );
    if (meal == null) return;

    void say(String message) => messenger.showSnackBar(SnackBar(content: Text(message)));
    try {
      await planNotifier.add(
        date: date,
        meal: meal,
        recipeId: suggestion.recipe.id,
        portions: suggestion.portions,
      );
    } on OwnRecipeNotSharedException {
      say(S.ownRecipeNotShared);
      return;
    } on PlanReadOnlyException {
      say(S.viewOnlyPlan);
      return;
    } on StorageWriteException {
      say(SS6.saveFailed);
      return;
    } on StateError {
      say(SS6.saveFailed);
      return;
    }
    say(S.addedToPlan);
  }
}
