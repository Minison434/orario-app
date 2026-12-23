import '../../../core/l10n/uk_compare.dart';
import '../../../core/money/money.dart';
import 'recipe.dart';

enum RecipeSort { byDefault, byName, byTime, byRating, byNewest, byPrice }

/// Cheapest first; no price goes last.
int _comparePrice(Money? a, Money? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return a.compareTo(b);
}

/// Newest first; no date goes last.
int _compareDate(DateTime? a, DateTime? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return b.compareTo(a);
}

/// Returns a new list, keeping the original order for ties.
/// [ratings] maps recipe id to the user's stars (missing means unrated).
/// [prices] maps recipe id to the price per serving (missing means no price).
/// [addedAt] maps recipe id to the date it was added (missing means no date).
List<Recipe> sortRecipes(
  List<Recipe> recipes,
  RecipeSort sort, {
  Map<String, int> ratings = const {},
  Map<String, Money> prices = const {},
  Map<String, DateTime> addedAt = const {},
}) {
  final indexed = recipes.indexed.toList();
  int tieBreak(int a, int b) => a.compareTo(b);

  indexed.sort((a, b) {
    final x = a.$2;
    final y = b.$2;
    final c = switch (sort) {
      RecipeSort.byDefault => 0,
      RecipeSort.byName => compareUk(x.title, y.title),
      RecipeSort.byTime => x.minutes.compareTo(y.minutes),
      RecipeSort.byRating => (ratings[y.id] ?? 0).compareTo(ratings[x.id] ?? 0),
      RecipeSort.byPrice => _comparePrice(prices[x.id], prices[y.id]),
      RecipeSort.byNewest => _compareDate(addedAt[x.id], addedAt[y.id]),
    };
    if (c != 0) return c;
    // Equal times or prices: alphabetical looks natural.
    if (sort == RecipeSort.byTime || sort == RecipeSort.byPrice) {
      final n = compareUk(x.title, y.title);
      if (n != 0) return n;
    }
    return tieBreak(a.$1, b.$1);
  });
  return [for (final e in indexed) e.$2];
}

/// Recipes of [category]; null means all.
List<Recipe> filterByCategory(List<Recipe> recipes, RecipeCategory? category) =>
    category == null
        ? recipes
        : recipes.where((r) => r.categories.contains(category)).toList();
