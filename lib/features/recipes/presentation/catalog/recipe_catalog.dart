import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/l10n/s_s3.dart';
import '../../../../core/l10n/strings.dart';
import '../../../../core/money/money.dart';
import '../../../../core/widgets/widgets.dart';
import '../../../own_recipes/data/own_recipes_providers.dart';
import '../../../preferences/data/preferences_providers.dart';
import '../../../ratings/data/ratings_repository.dart';
import '../../../saved/data/saved_recipes.dart';
import '../../data/seed_repository.dart';
import '../../domain/quick_filters.dart';
import '../../domain/recipe.dart';
import '../../domain/recipe_sort.dart';
import '../category_labels.dart';
import '../filter_menu.dart';
import 'catalog_data.dart';
import 'catalog_recipe_tile.dart';
import 'category_grid.dart';
import 'collection_strip.dart';
import 'quick_chips.dart';

/// The list of recipes: the recipes tab, or the page of one [category].
class RecipeCatalog extends ConsumerStatefulWidget {
  const RecipeCatalog({super.key, this.category});

  final RecipeCategory? category;

  @override
  ConsumerState<RecipeCatalog> createState() => _RecipeCatalogState();
}

class _RecipeCatalogState extends ConsumerState<RecipeCatalog> {
  /// Width of the list from which cards go in two columns.
  static const _twoColumnsFrom = 560.0;

  /// Short names for the button (the menu shows the full names).
  static const _sortShort = {
    RecipeSort.byDefault: S.sortDefault,
    RecipeSort.byNewest: SS3.sortNewest,
    RecipeSort.byPrice: SS3.sortCheaper,
    RecipeSort.byTime: S.sortTimeShort,
    RecipeSort.byRating: S.sortRating,
    RecipeSort.byName: S.sortName,
  };

  static const _sortLabels = {
    RecipeSort.byDefault: S.sortDefault,
    RecipeSort.byNewest: SS3.sortNewest,
    RecipeSort.byPrice: SS3.sortCheaper,
    RecipeSort.byTime: S.sortTime,
    RecipeSort.byRating: S.sortRating,
    RecipeSort.byName: S.sortName,
  };

  final _search = TextEditingController();
  String _query = '';
  RecipeSort _sort = RecipeSort.byDefault;
  bool _showAll = false;
  bool _savedOnly = false;
  bool _quickTime = false;
  bool _quickPrice = false;
  bool _highProtein = false;
  bool _ownOnly = false;
  bool _allCategories = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  QuickFilters get _filters => QuickFilters(
        maxMinutes: _quickTime ? 20 : null,
        maxServingPrice: _quickPrice ? const Money.uah(40) : null,
        highProtein: _highProtein,
        ownOnly: _ownOnly,
        savedOnly: _savedOnly,
      );

  void _clearSearch() => setState(() {
        _search.clear();
        _query = '';
      });

  void _reset() => setState(() {
        _search.clear();
        _query = '';
        _savedOnly = false;
        _quickTime = false;
        _quickPrice = false;
        _highProtein = false;
        _ownOnly = false;
      });

  /// The sheet with the rarer filters; a switch applies at once.
  void _openFilters({required bool hasUnfit}) {
    showOSheetBuilder<void>(
      context,
      (_) => StatefulBuilder(
        builder: (context, setSheet) {
          Widget option(String key, String label, bool value, ValueChanged<bool> set) =>
              SwitchListTile(
                key: ValueKey(key),
                contentPadding: EdgeInsets.zero,
                title: Text(label),
                value: value,
                onChanged: (v) {
                  setState(() => set(v));
                  setSheet(() {});
                },
              );
          return OSheet(
            title: SS3.filters,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                option('quick_protein', SS3.quickProtein, _highProtein, (v) => _highProtein = v),
                option('quick_own', SS3.quickOwn, _ownOnly, (v) => _ownOnly = v),
                if (hasUnfit)
                  option('toggle_hidden', SS3.withoutHidden, !_showAll, (v) => _showAll = !v),
              ],
            ),
          );
        },
      ),
    );
  }

  void _retry() {
    ref.invalidate(baseSeedProvider);
    ref.invalidate(ownRecipesProvider);
    ref.invalidate(seedDataProvider);
  }

  void _openCategory(RecipeCategory c) {
    context.go('/recipes/category/${c.name}');
  }

  @override
  Widget build(BuildContext context) {
    final category = widget.category;
    final seed = ref.watch(seedDataProvider);
    // While Riverpod retries a failed provider, the ones waiting for it only look loading,
    // so the sources are checked for an error too.
    final failed = !seed.hasValue &&
        [seed, ref.watch(baseSeedProvider), ref.watch(ownRecipesProvider)]
            .any((v) => v.hasError && !v.hasValue);

    return OPage.slivers(
      title: category == null ? S.recipes : categoryLabel(category),
      showBack: category != null,
      actions: [
        if (category == null)
          IconButton.filledTonal(
            tooltip: S.ownAdd,
            icon: const Icon(Icons.add_rounded),
            onPressed: () => context.push('/add-recipe'),
          ),
      ],
      slivers: failed
          ? [SliverToBoxAdapter(child: ErrorState(onRetry: _retry))]
          : seed.when(
              skipLoadingOnReload: true,
              loading: () => const [SliverToBoxAdapter(child: SkeletonList(count: 6))],
              error: (_, _) => [SliverToBoxAdapter(child: ErrorState(onRetry: _retry))],
              data: _content,
            ),
    );
  }

  List<Widget> _content(SeedData data) {
    final category = widget.category;
    final numbers = ref.watch(catalogNumbersProvider);
    final fits = ref.watch(recipeFitProvider);
    final saved = ref.watch(savedSetProvider);
    final filters = _filters;
    final plain = _query.trim().isEmpty && filters.isEmpty;

    final found = ref.watch(recipeIndexProvider)?.search(_query) ?? const <Recipe>[];
    final matching = applyQuickFilters(
      filterByCategory(found, category),
      filters,
      servingPrice: numbers.servingPrice,
      isHighProtein: numbers.highProtein,
      savedIds: saved,
    );
    // Dishes the person's allergens or kitchen rule out are hidden unless "show all" is on.
    final hidden = matching.where((r) => !fits(r)).length;
    final visible = _showAll ? matching : matching.where(fits).toList();
    final hasUnfit = !data.recipes.every(fits);

    final own = ref.watch(ownByIdProvider);
    final recipes = sortRecipes(
      visible,
      _sort,
      ratings: ref.watch(ratingsProvider).value ?? const <String, int>{},
      prices: {
        if (_sort == RecipeSort.byPrice)
          for (final r in visible)
            r.id: ?numbers.servingPrice(r),
      },
      addedAt: {
        if (_sort == RecipeSort.byNewest)
          for (final r in own.values)
            r.id: ?r.createdAt,
      },
    );

    return [
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.only(bottom: Gap.md),
          child: SearchBar(
            controller: _search,
            hintText: SS3.searchHint,
            leading: const Icon(Icons.search_rounded),
            trailing: [
              if (_search.text.isNotEmpty)
                IconButton(
                  tooltip: SS3.clearSearch,
                  icon: const Icon(Icons.close_rounded),
                  onPressed: _clearSearch,
                ),
            ],
            elevation: const WidgetStatePropertyAll(0),
            onChanged: (v) => setState(() => _query = v),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: QuickChips(
          savedCount: saved.length,
          savedOnly: _savedOnly,
          quickTime: _quickTime,
          quickPrice: _quickPrice,
          moreCount: (_highProtein ? 1 : 0) + (_ownOnly ? 1 : 0) + (hasUnfit && _showAll ? 1 : 0),
          onSavedOnly: (v) => setState(() => _savedOnly = v),
          onQuickTime: (v) => setState(() => _quickTime = v),
          onQuickPrice: (v) => setState(() => _quickPrice = v),
          onMore: () => _openFilters(hasUnfit: hasUnfit),
        ),
      ),
      if (category == null && plain) ...[
        const SliverToBoxAdapter(child: CollectionStrip()),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.only(top: Gap.md),
            child: CategoryGrid(
              recipes: data.recipes,
              expanded: _allCategories,
              onToggle: () => setState(() => _allCategories = !_allCategories),
              onSelected: _openCategory,
            ),
          ),
        ),
      ],
      const SliverToBoxAdapter(child: SizedBox(height: Gap.lg)),
      SliverToBoxAdapter(
        child: _header(
          category != null || plain ? SS3.allRecipes(recipes.length) : SS3.found(recipes.length),
        ),
      ),
      if (recipes.isEmpty)
        SliverToBoxAdapter(
          child: EmptyState(
            title: S.nothingFound,
            message: _savedOnly && saved.isEmpty ? SS3.queueEmpty : SS3.tryOther,
            actionLabel: plain ? null : S.resetFilters,
            onAction: plain ? null : _reset,
          ),
        )
      else
        _list(recipes),
      if (hidden > 0 && !_showAll) SliverToBoxAdapter(child: _hiddenLine(hidden)),
    ];
  }

  /// Says at the end of the list how many dishes are not in it.
  Widget _hiddenLine(int hidden) => Wrap(
        alignment: WrapAlignment.center,
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: Gap.sm,
        children: [
          Text(S.hiddenByPrefs(hidden), style: Theme.of(context).textTheme.bodySmall),
          TextButton(
            onPressed: () => setState(() => _showAll = true),
            child: const Text(S.showAllDishes),
          ),
        ],
      );

  Widget _header(String text) {
    final title = Text(text, style: Theme.of(context).textTheme.titleMedium);
    final menu = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 190),
      child: FilterMenu<RecipeSort>(
        icon: Icons.sort_rounded,
        tooltip: S.sortMenu,
        value: _sort,
        label: _sortShort[_sort]!,
        items: _sortLabels,
        onSelected: (v) => setState(() => _sort = v),
      ),
    );
    final large = MediaQuery.textScalerOf(context).scale(14) / 14 > 1.3 || MediaQuery.sizeOf(context).width < 360;
    return Padding(
      padding: const EdgeInsets.only(bottom: Gap.sm),
      child: large
          ? Wrap(
              spacing: Gap.sm,
              runSpacing: Gap.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [title, menu],
            )
          : Row(
              children: [
                Expanded(child: title),
                const SizedBox(width: Gap.sm),
                Flexible(child: menu),
              ],
            ),
    );
  }

  Widget _list(List<Recipe> recipes) => SliverLayoutBuilder(
        builder: (context, constraints) {
          final columns = constraints.crossAxisExtent >= _twoColumnsFrom ? 2 : 1;
          Widget tile(int i) => CatalogRecipeTile(key: ValueKey(recipes[i].id), recipe: recipes[i]);
          return SliverList.builder(
            itemCount: (recipes.length + columns - 1) ~/ columns,
            itemBuilder: (context, row) {
              final first = row * columns;
              return Padding(
                padding: const EdgeInsets.only(bottom: Gap.md),
                child: columns == 1
                    ? tile(first)
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: tile(first)),
                          const SizedBox(width: Gap.md),
                          Expanded(
                            child: first + 1 < recipes.length
                                ? tile(first + 1)
                                : const SizedBox.shrink(),
                          ),
                        ],
                      ),
              );
            },
          );
        },
      );
}
