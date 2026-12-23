import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/s_s2.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/theme/tokens.dart';
import '../../../core/widgets/chip_row.dart';
import '../../../core/widgets/o_sheet.dart';
import '../../family_group/data/data_scope.dart';
import '../../preferences/data/preferences_providers.dart';
import '../../preferences/presentation/dish_warnings.dart';
import '../../ratings/data/ratings_repository.dart';
import '../../recipes/data/seed_repository.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/domain/recipe_sort.dart';
import '../../recipes/presentation/category_labels.dart';
import '../../recipes/presentation/recipe_visual.dart';
import '../../recommendations/data/recommendation_providers.dart';
import '../../saved/data/saved_recipes.dart';
import '../data/planner_providers.dart';
import '../domain/meal_plan.dart';
import '../domain/meal_suitability.dart';
import '../domain/shareable_recipe.dart';
import 'date_labels.dart';
import 'shown_sum.dart';

/// Which dishes the picker lists.
enum PickerScope { forMeal, all, saved, favorites, leftovers, recent }

/// Bottom sheet to choose a dish for [meal]. Returns the chosen recipe or null.
Future<Recipe?> pickRecipe(BuildContext context, {MealType? meal}) =>
    showOSheetBuilder<Recipe>(context, (_) => _RecipePicker(meal: meal));

/// Newest planned dishes first, each recipe once, at most [limit].
List<String> recentRecipeIds(MealPlan plan, {int limit = 40}) {
  final entries = [...plan.entries]..sort((a, b) => b.date.compareTo(a.date));
  final seen = <String>{};
  return [
    for (final e in entries)
      if (seen.add(e.recipeId)) e.recipeId,
  ].take(limit).toList();
}

class _RecipePicker extends ConsumerStatefulWidget {
  const _RecipePicker({this.meal});

  final MealType? meal;

  @override
  ConsumerState<_RecipePicker> createState() => _RecipePickerState();
}

class _RecipePickerState extends ConsumerState<_RecipePicker> {
  String _query = '';
  late final PickerScope _start = widget.meal == null ? PickerScope.all : PickerScope.forMeal;
  late PickerScope _scope = _start;
  RecipeCategory? _category;
  bool _filtersOpen = false;
  bool _showAll = false;

  /// The dishes of the chosen scope, in its own order.
  List<Recipe> _scoped(List<Recipe> recipes) {
    final byId = {for (final r in recipes) r.id: r};
    List<Recipe> byIds(Iterable<String> ids) =>
        [for (final id in ids) if (byId[id] != null) byId[id]!];

    switch (_scope) {
      case PickerScope.forMeal:
        return recipes.where((r) => suitsMeal(widget.meal!, r)).toList();
      case PickerScope.all:
        return recipes;
      case PickerScope.saved:
        return byIds(ref.watch(savedRecipesProvider).value ?? const []);
      case PickerScope.favorites:
        final ratings = ref.watch(ratingsProvider).value ?? const <String, int>{};
        return recipes.where((r) => (ratings[r.id] ?? 0) >= 4).toList()
          ..sort((a, b) => ratings[b.id]!.compareTo(ratings[a.id]!));
      case PickerScope.leftovers:
        return byIds([for (final s in ref.watch(recommendationsProvider)) s.recipe.id]);
      case PickerScope.recent:
        final plan = ref.watch(mealPlanProvider).value ?? const MealPlan([]);
        return byIds(recentRecipeIds(plan));
    }
  }

  String _emptyText(bool scopeIsEmpty) => !scopeIsEmpty
      ? S.nothingFound
      : switch (_scope) {
          PickerScope.recent => S.pickerNoRecent,
          PickerScope.favorites => S.pickerNoFavorites,
          PickerScope.saved => SS2.pickerNoSaved,
          PickerScope.leftovers => SS2.pickerNoLeftovers,
          PickerScope.forMeal || PickerScope.all => S.nothingFound,
        };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final shared = ref.watch(sharedPlanProvider);
    // Own recipes are not offered for a shared plan (nobody else could open them).
    final recipes = [
      for (final r in ref.watch(seedDataProvider).value?.recipes ?? const <Recipe>[])
        if (!shared || isShareableRecipeId(r.id)) r,
    ];
    final q = _query.trim().toLowerCase();

    // The scope, then the category and the search text.
    final scoped = _scoped(recipes);
    final matching = scoped
        .where((r) => _category == null || r.categories.contains(_category))
        .where((r) => q.isEmpty || r.title.toLowerCase().contains(q))
        .toList();
    // Dishes the person's allergens or kitchen rule out, unless "show all" is on.
    final fits = ref.watch(recipeFitProvider);
    final hidden = matching.where((r) => !fits(r)).length;
    final shown = _showAll ? matching : matching.where(fits).toList();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.85,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.md),
              child: Semantics(
                header: true,
                child: Text(S.chooseDish, style: theme.textTheme.titleLarge),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
              child: TextField(
                decoration: const InputDecoration(
                  hintText: S.search,
                  prefixIcon: Icon(Icons.search_rounded),
                ),
                onChanged: (v) => setState(() => _query = v),
              ),
            ),
            const SizedBox(height: Gap.sm),
            // The chips scroll away with the list: on a small screen with large
            // text there is no room to keep them.
            Expanded(
              child: CustomScrollView(
                slivers: [
                  SliverToBoxAdapter(child: _filters(hidden, recipes)),
                  if (shared)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(Gap.lg, 0, Gap.lg, Gap.xs),
                        child: Text(S.ownRecipeNotShared, style: theme.textTheme.bodySmall),
                      ),
                    ),
                  if (shown.isEmpty)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.xl),
                        child: Text(_emptyText(scoped.isEmpty), textAlign: TextAlign.center),
                      ),
                    )
                  else
                    SliverList.builder(
                      itemCount: shown.length,
                      itemBuilder: (context, i) => _DishRow(recipe: shown[i]),
                    ),
                  SliverPadding(
                    padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _filters(int hidden, List<Recipe> recipes) {
    const side = EdgeInsets.symmetric(horizontal: Gap.lg);
    final meal = widget.meal;
    // What was chosen under "Фільтри" and is not seen in the first row of chips.
    final active = [
      if (_scope == PickerScope.recent) S.pickerRecent,
      if (_scope == PickerScope.all && meal != null) S.pickerAll,
      if (_category != null) categoryLabel(_category!),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ChipRow<PickerScope>(
          padding: side,
          items: [
            ChipItem(
              value: _start,
              label: meal == null ? S.pickerAll : S.pickerForMeal(mealLabel(meal)),
            ),
            const ChipItem(value: PickerScope.saved, label: SS2.wantToCook),
            const ChipItem(value: PickerScope.favorites, label: S.pickerFavorites),
            const ChipItem(value: PickerScope.leftovers, label: SS2.pickerLeftovers),
          ],
          selected: {_scope},
          onTap: (v) => setState(() => _scope = v),
        ),
        Padding(
          padding: side,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              TextButton.icon(
                key: const ValueKey('picker_filters'),
                style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                onPressed: () => setState(() => _filtersOpen = !_filtersOpen),
                icon: Badge(
                  isLabelVisible: active.isNotEmpty,
                  label: Text('${active.length}'),
                  child: const Icon(Icons.tune_rounded),
                ),
                label: Text([SS2.filters, ...active].join(' · ')),
              ),
              if (hidden > 0)
                TextButton(
                  key: const ValueKey('toggle_hidden'),
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => setState(() => _showAll = !_showAll),
                  child: Text(_showAll ? SS2.hiddenShowingAll : SS2.hiddenCount(hidden)),
                ),
            ],
          ),
        ),
        if (_filtersOpen) ...[
          ChipRow<PickerScope>(
            padding: side,
            items: [
              // Without a meal "all" is already in the first row.
              if (meal != null) const ChipItem(value: PickerScope.all, label: S.pickerAll),
              const ChipItem(value: PickerScope.recent, label: S.pickerRecent),
            ],
            selected: {_scope},
            onTap: (v) => setState(() => _scope = _scope == v ? _start : v),
          ),
          ChipRow<RecipeCategory>(
            padding: side,
            items: [
              // A category without recipes would only show an empty list.
              for (final c in RecipeCategory.values)
                if (filterByCategory(recipes, c).isNotEmpty) ChipItem(value: c, label: categoryLabel(c)),
            ],
            selected: {?_category},
            onTap: (c) => setState(() => _category = _category == c ? null : c),
          ),
        ],
      ],
    );
  }
}

class _DishRow extends ConsumerWidget {
  const _DishRow({required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final cost = ref.watch(costCalculatorProvider)?.dishCost(
          recipe,
          portions: recipe.servings,
          cityId: ref.watch(selectedCityProvider).id,
        );
    final price = cost == null ? SS2.pickerNoPrice : shownSum(cost.perServing, incomplete: !cost.isComplete);

    return InkWell(
      onTap: () => Navigator.of(context).pop(recipe),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: Gap.sm),
        child: Row(
          children: [
            ExcludeSemantics(child: RecipePicture(recipe: recipe, size: 56)),
            const SizedBox(width: Gap.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(recipe.title, style: theme.textTheme.bodyLarge),
                  Text(
                    '${formatMinutes(recipe.minutes)} · $price',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                  ),
                  DishWarnings(recipe: recipe),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
