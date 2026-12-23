import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/s_own.dart';
import '../../../core/l10n/s_s4.dart';
import '../../../core/l10n/strings.dart';
import '../../../core/platform/image_sharer.dart';
import '../../../core/storage/safe_prefs.dart';
import '../../../core/widgets/widgets.dart';
import '../../family/data/family_providers.dart';
import '../../family/domain/family.dart';
import '../../nutrition/data/nutrition_providers.dart';
import '../../own_recipes/data/own_recipes_providers.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/copy_week.dart';
import '../../planner/domain/meal_plan.dart';
import '../../planner/presentation/add_to_plan_sheet.dart';
import '../../preferences/presentation/dish_warnings.dart';
import '../../ratings/data/ratings_repository.dart';
import '../../ratings/presentation/star_rating.dart';
import '../../saved/data/saved_recipes.dart';
import '../../shopping/data/extra_items_provider.dart';
import '../../shopping/data/text_sharer.dart';
import '../../shopping/domain/extra_items.dart';
import '../data/seed_repository.dart';
import '../domain/cooking.dart';
import '../domain/recipe.dart';
import '../domain/recipe_share_text.dart';
import 'category_labels.dart';
import 'detail/detail_skeleton.dart';
import 'detail/money_card.dart';
import 'detail/nutrition_card.dart';
import 'detail/recipe_sections.dart';
import 'detail/shopping_titles.dart';
import 'recipe_visual.dart';

class RecipeDetailScreen extends ConsumerStatefulWidget {
  const RecipeDetailScreen({super.key, required this.recipeId});

  final String recipeId;

  @override
  ConsumerState<RecipeDetailScreen> createState() => _RecipeDetailScreenState();
}

class _RecipeDetailScreenState extends ConsumerState<RecipeDetailScreen> {
  int? _portions;
  bool _addingToShopping = false;

  /// The portions of the whole page: the screen, the shared text and picture,
  /// cooking and shopping. With a family the dish is shown for everybody.
  int _shownPortions(Recipe recipe, FamilySummary family) =>
      _portions ?? (family.isEmpty ? recipe.servings : family.defaultPortionsFor(recipe.portionGroup));

  void _snack(ScaffoldMessengerState messenger, String text, {String? actionLabel, VoidCallback? onAction}) {
    if (!messenger.mounted) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(SnackBar(
      content: Text(text),
      persist: false,
      duration: const Duration(seconds: 6),
      action: actionLabel == null ? null : SnackBarAction(label: actionLabel, onPressed: onAction!),
    ));
  }

  /// Runs a save; a failure is said in a snackbar. True when it succeeded.
  Future<bool> _guard(ScaffoldMessengerState messenger, Future<void> Function() save) async {
    try {
      await save();
      return true;
    } on StorageWriteException {
      _snack(messenger, SS4.saveFailed);
    } on PlanReadOnlyException {
      _snack(messenger, SS4.saveFailed);
    } on StateError {
      _snack(messenger, SS4.saveFailed);
    }
    return false;
  }

  Future<void> _shareText(Recipe recipe, Map<String, String> names, int portions) async {
    final messenger = ScaffoldMessenger.of(context);
    final text = recipeShareText(
      title: recipe.title,
      servings: portions,
      minutes: recipe.minutes,
      ingredients: [
        for (final line in recipe.ingredients)
          '${names[line.ingredientId] ?? line.ingredientId}: ${lineQuantity(line, recipe, portions)}',
      ],
      steps: [for (final s in recipe.steps) renderStep(s, portions, recipe.servings)],
    );
    final opened = await ref.read(textSharerProvider).share(text);
    if (!opened) _snack(messenger, S.recipeShareCopied);
  }

  Future<void> _toPlan(Recipe recipe, int portions) async {
    final messenger = ScaffoldMessenger.of(context);
    final plan = ref.read(mealPlanProvider.notifier);
    final entry = await showOSheetBuilder<PlanEntry>(
      context,
      (_) => AddToPlanSheet(recipeId: recipe.id, initialPortions: portions),
    );
    if (entry == null) return;
    _snack(
      messenger,
      SS4.addedToPlan,
      actionLabel: SS4.undo,
      onAction: () => _guard(messenger, () => plan.removeEntries([entry])),
    );
  }

  Future<void> _toShopping(Recipe recipe, Map<String, String> names, int portions) async {
    if (_addingToShopping) return;
    _addingToShopping = true;
    final messenger = ScaffoldMessenger.of(context);
    // The container outlives the screen: undo still works after it is closed.
    final container = ProviderScope.containerOf(context, listen: false);
    final titles = [
      for (final line in recipe.ingredients)
        recipeShoppingTitle(
          name: names[line.ingredientId] ?? line.ingredientId,
          quantity: lineQuantity(line, recipe, portions),
          recipeTitle: recipe.title,
        ),
    ];
    try {
      await _guard(messenger, () async {
        final current = await container.read(extraItemsProvider.future);
        switch (planShoppingAdd(current, recipe.title, titles)) {
          case ShoppingPlan.alreadyThere:
            _snack(messenger, SS4.alreadyInShopping);
          case ShoppingPlan.full:
            _snack(messenger, SS4.shoppingFull);
          case ShoppingPlan.differs:
            _snack(
              messenger,
              SS4.differsInShopping,
              actionLabel: SS4.replace,
              onAction: () => _replaceShopping(messenger, container, recipe.title, titles),
            );
          case ShoppingPlan.add:
            final ids = await _addItems(container, titles);
            if (ids == null) {
              _snack(messenger, SS4.shoppingFull);
              return;
            }
            _snack(
              messenger,
              SS4.addedToShopping,
              actionLabel: SS4.undo,
              onAction: () => _guard(messenger, () => _removeItems(container, ids)),
            );
        }
      });
    } finally {
      _addingToShopping = false;
    }
  }

  List<ExtraItem> _extras(ProviderContainer container) => container.read(extraItemsProvider).value ?? const [];

  /// Adds all [titles] and returns the ids of the new items; null (and nothing
  /// added) when the list cannot take them.
  Future<Set<String>?> _addItems(ProviderContainer container, List<String> titles) async {
    final notifier = container.read(extraItemsProvider.notifier);
    final before = {for (final i in _extras(container)) i.id};
    var all = true;
    for (final title in titles) {
      if (!await notifier.add(title)) {
        all = false;
        break;
      }
    }
    final added = {
      for (final i in _extras(container))
        if (!before.contains(i.id)) i.id,
    };
    if (all) return added;
    await _removeItems(container, added);
    return null;
  }

  Future<void> _removeItems(ProviderContainer container, Set<String> ids) async {
    final notifier = container.read(extraItemsProvider.notifier);
    for (final id in ids) {
      await notifier.remove(id);
    }
  }

  /// Swaps the items of this recipe for [titles]; undo brings the old ones back.
  Future<void> _replaceShopping(
    ScaffoldMessengerState messenger,
    ProviderContainer container,
    String recipeTitle,
    List<String> titles,
  ) =>
      _guard(messenger, () async {
        final current = await container.read(extraItemsProvider.future);
        final old = recipeShoppingItems(current, recipeTitle);
        if (current.length - old.length + titles.length > maxExtraItems) {
          _snack(messenger, SS4.shoppingFull);
          return;
        }
        await _removeItems(container, {for (final i in old) i.id});
        final ids = await _addItems(container, titles);
        if (ids == null) {
          _snack(messenger, SS4.shoppingFull);
          return;
        }
        _snack(
          messenger,
          SS4.addedToShopping,
          actionLabel: SS4.undo,
          onAction: () => _guard(messenger, () async {
            await _removeItems(container, ids);
            final notifier = container.read(extraItemsProvider.notifier);
            for (final item in old) {
              final restored = await _addItems(container, [item.title]);
              if (restored != null && item.checked) {
                for (final id in restored) {
                  await notifier.toggle(id);
                }
              }
            }
          }),
        );
      });

  Future<void> _delete(Recipe recipe) async {
    final messenger = ScaffoldMessenger.of(context);
    final plan = ref.read(mealPlanProvider.notifier);
    final own = ref.read(ownRecipesProvider.notifier);
    final sure = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text(S.ownDelete),
        content: const Text(S.ownDeleteAsk),
        actions: [
          TextButton(onPressed: () => Navigator.of(c).pop(false), child: const Text(S.cancel)),
          FilledButton(onPressed: () => Navigator.of(c).pop(true), child: const Text(S.ownDelete)),
        ],
      ),
    );
    if (sure != true) return;
    final removed = await _guard(messenger, () async {
      await plan.removeRecipe(recipe.id);
      await own.remove(recipe.id);
    });
    if (removed && mounted) _back();
  }

  void _back() {
    if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    } else {
      context.go('/recipes');
    }
  }

  @override
  Widget build(BuildContext context) {
    final seed = ref.watch(seedDataProvider);
    final data = seed.value;
    final recipe = data?.recipesById[widget.recipeId];
    final family = ref.watch(familySummaryProvider);
    final scheme = Theme.of(context).colorScheme;
    // Solid round buttons stay readable over any picture, in both themes.
    final round = IconButton.styleFrom(
      backgroundColor: scheme.surface,
      foregroundColor: scheme.onSurface,
      fixedSize: const Size.square(Gap.minTouch),
    );
    final names = <String, String>{
      if (data != null)
        for (final i in data.ingredients.values) i.id: i.name,
    };
    final portions = recipe == null ? 0 : _shownPortions(recipe, family);

    final Widget body;
    if (data == null) {
      body = seed.hasError
          ? ErrorState(onRetry: () {
              ref.invalidate(baseSeedProvider);
              ref.invalidate(seedDataProvider);
            })
          : const DetailSkeleton();
    } else if (recipe == null) {
      body = EmptyState(title: SS4.gone, actionLabel: SS4.toRecipes, onAction: () => context.go('/recipes'));
    } else {
      body = _content(recipe, names, portions, family);
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        // Clear over the picture, solid once the text scrolls under it.
        backgroundColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.scrolledUnder) ? scheme.surface : Colors.transparent,
        ),
        leading: Center(child: BackButton(style: round, onPressed: _back)),
        actions: [
          if (recipe != null) ..._actions(recipe, names, portions, round),
          const SizedBox(width: Gap.xs),
        ],
      ),
      body: body,
      bottomNavigationBar: recipe == null
          ? null
          : ActionBar(
              primaryLabel: SS4.toPlan,
              onPrimary: () => _toPlan(
                recipe,
                _portions ?? ref.read(familySummaryProvider).defaultPortionsFor(recipe.portionGroup),
              ),
              leading: FilledButton.tonal(
                key: const ValueKey('start_cooking'),
                onPressed: () => context.push('/cook/${recipe.id}?p=$portions'),
                child: const Text(S.cookStart),
              ),
            ),
    );
  }

  List<Widget> _actions(Recipe recipe, Map<String, String> names, int portions, ButtonStyle round) {
    final saved = ref.watch(savedSetProvider).contains(recipe.id);
    // Without a picture channel (not Android) the only way to share is the text.
    final canPicture = ref.watch(imageSharerProvider) is! NoImageSharer;
    return [
      if (canPicture)
        PopupMenuButton<bool>(
          key: const ValueKey('share_recipe'),
          tooltip: S.recipeShare,
          style: round,
          icon: const Icon(Icons.ios_share_rounded),
          onSelected: (picture) {
            if (picture) {
              context.push('/share-card/${recipe.id}?p=$portions');
            } else {
              _shareText(recipe, names, portions);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: true, child: Text(SS4.shareAsPicture)),
            PopupMenuItem(value: false, child: Text(SS4.shareAsText)),
          ],
        )
      else
        IconButton(
          key: const ValueKey('share_recipe'),
          style: round,
          tooltip: S.recipeShare,
          icon: const Icon(Icons.ios_share_rounded),
          onPressed: () => _shareText(recipe, names, portions),
        ),
      IconButton(
        key: const ValueKey('save_recipe'),
        style: round,
        tooltip: saved ? S.savedRemove : S.savedAdd,
        icon: Icon(saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded),
        onPressed: () {
          final messenger = ScaffoldMessenger.of(context);
          final notifier = ref.read(savedRecipesProvider.notifier);
          _guard(messenger, () => notifier.toggle(recipe.id));
        },
      ),
      PopupMenuButton<String>(
        tooltip: SS4.more,
        style: round,
        icon: const Icon(Icons.more_horiz_rounded),
        onSelected: (v) {
          switch (v) {
            case 'collection':
              context.push('/collections/pick?recipe=${recipe.id}');
            case 'edit':
              context.push('/own-recipe/${recipe.id}');
            case 'delete':
              _delete(recipe);
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'collection', child: Text(SS4.toCollection)),
          if (recipe.isOwn) ...const [
            PopupMenuItem(value: 'edit', child: Text(S.ownEdit)),
            PopupMenuItem(value: 'delete', child: Text(S.ownDelete)),
          ],
        ],
      ),
    ];
  }

  Widget _content(Recipe recipe, Map<String, String> names, int portions, FamilySummary family) {
    final theme = Theme.of(context);
    final calc = ref.watch(costCalculatorProvider);
    final nutrition = ref.watch(nutritionCalculatorProvider)?.recipe(recipe, portions: portions);
    final stars = ref.watch(ratingsProvider).value?[recipe.id] ?? 0;
    final needsFix = recipe.isOwn &&
        (ref.watch(ownRecipesProvider).value?.any((r) => r.id == recipe.id && r.needsFix) ?? false);

    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: Gap.x3),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: Gap.contentMaxWidth),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LayoutBuilder(
                builder: (context, box) => SizedBox(
                  width: box.maxWidth,
                  child: RecipePicture(recipe: recipe, height: box.maxWidth * 3 / 4, radius: 0, hero: true),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(
                  Gap.screen(MediaQuery.sizeOf(context).width),
                  Gap.lg,
                  Gap.screen(MediaQuery.sizeOf(context).width),
                  0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(recipe.title, style: theme.textTheme.headlineSmall),
                    const SizedBox(height: Gap.sm),
                    Wrap(
                      spacing: Gap.sm,
                      runSpacing: Gap.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        MetaChip(icon: Icons.schedule_rounded, text: formatMinutes(recipe.minutes)),
                        if (recipe.categories.isNotEmpty)
                          MetaChip(icon: Icons.restaurant_rounded, text: categoryLabel(recipe.categories.first)),
                        if (recipe.isOwn) const StatusBadge(SS4.ownRecipe),
                        if (needsFix) const StatusBadge(SOwn.needsFix, tone: BadgeTone.tomato),
                      ],
                    ),
                    if (calc != null) ...[
                      const SizedBox(height: Gap.xl),
                      MoneyCard(
                        recipe: recipe,
                        names: names,
                        portions: portions,
                        onPortions: (v) => setState(() => _portions = v),
                        calculator: calc,
                        cityId: ref.watch(selectedCityProvider).id,
                        approximate: ref.watch(pricesApproximateProvider),
                      ),
                    ],
                    if (nutrition != null) ...[
                      const SizedBox(height: Gap.sm),
                      NutritionCard(recipe: recipe, nutrition: nutrition),
                    ],
                    DishWarnings(recipe: recipe, detailed: true),
                    const SizedBox(height: Gap.xl),
                    IngredientsSection(
                      recipe: recipe,
                      names: names,
                      portions: portions,
                      onToShopping: () => _toShopping(recipe, names, portions),
                    ),
                    const SizedBox(height: Gap.xl),
                    StepsSection(recipe: recipe, portions: portions),
                    const SizedBox(height: Gap.xl),
                    if (recipe.storage != null) StorageNote(storage: recipe.storage!),
                    if (recipe.videoUrl != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton.icon(
                          onPressed: () =>
                              launchUrl(Uri.parse(recipe.videoUrl!), mode: LaunchMode.externalApplication),
                          icon: const Icon(Icons.play_circle_outline_rounded),
                          label: const Text(S.ownVideoOpen),
                        ),
                      ),
                    const SizedBox(height: Gap.sm),
                    Wrap(
                      spacing: Gap.sm,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(S.yourRating, style: theme.textTheme.titleSmall),
                        StarRating(
                          stars: stars,
                          onChanged: (v) {
                            final messenger = ScaffoldMessenger.of(context);
                            final ratings = ref.read(ratingsProvider.notifier);
                            _guard(messenger, () => ratings.rate(recipe.id, v));
                          },
                        ),
                      ],
                    ),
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
