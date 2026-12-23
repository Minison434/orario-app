import '../../own_recipes/domain/recipe_text.dart';
import 'ingredient.dart';
import 'recipe.dart';

final _apostrophes = RegExp("['’\u02BC‘`]");
final _spaces = RegExp(r'\s+');
final _notWordChar = RegExp(r'[^\p{L}\p{N}]+', unicode: true);

/// Folds a string for search: lowercase, no apostrophes, ґ→г, є→е, single spaces, trimmed.
String searchFold(String s) => s
    .toLowerCase()
    .replaceAll(_apostrophes, '')
    .replaceAll('ґ', 'г')
    .replaceAll('є', 'е')
    .replaceAll(_spaces, ' ')
    .trim();

/// First word of an already folded name (letters and digits only), or '' when there is none.
String _firstWordOf(String folded) {
  for (final w in folded.split(_notWordChar)) {
    if (w.isNotEmpty) return w;
  }
  return '';
}

/// Length of the common start of [word] and [firstWord].
int _commonPrefix(String word, String firstWord) {
  final shortest = word.length < firstWord.length ? word.length : firstWord.length;
  var common = 0;
  while (common < shortest && word.codeUnitAt(common) == firstWord.codeUnitAt(common)) {
    common++;
  }
  return common;
}

/// Whether a catalog name [firstWord] is plausibly the same product as the typed [word].
/// Guards against matchCatalog alone, which links "борщу" to "борошно" (a shared start
/// of three letters is not enough for a short word).
bool _plausibleForm(String word, String firstWord) {
  final shortest = word.length < firstWord.length ? word.length : firstWord.length;
  final common = _commonPrefix(word, firstWord);
  return common >= 4 ||
      shortest - common <= 1 ||
      (word.length - firstWord.length).abs() <= 1;
}

/// Search over the catalog of recipes. All strings are folded once in the constructor.
class RecipeSearchIndex {
  RecipeSearchIndex(List<Recipe> recipes, Map<String, Ingredient> ingredients) {
    _recipes = List.unmodifiable(recipes);
    _titles = [for (final r in recipes) searchFold(r.title)];
    _recipeIngredientIds = [
      for (final r in recipes) {for (final line in r.ingredients) line.ingredientId},
    ];
    _catalog = {
      for (final e in ingredients.entries) e.key: searchFold(e.value.name),
    };
    _catalogFirstWord = {
      for (final e in _catalog.entries) e.key: _firstWordOf(e.value),
    };
  }

  late final List<Recipe> _recipes;
  late final List<String> _titles;
  late final List<Set<String>> _recipeIngredientIds;

  /// Ingredient id to its folded name.
  late final Map<String, String> _catalog;

  /// Ingredient id to the first word of its folded name.
  late final Map<String, String> _catalogFirstWord;

  /// Recipes matching every word of [query], in the input order. A blank query gives all recipes.
  List<Recipe> search(String query) {
    final words = searchFold(query)
        .split(_notWordChar)
        .where((w) => w.isNotEmpty)
        .toSet();
    if (words.isEmpty) return _recipes.toList();

    // Computed once per search, not per recipe.
    final productIds = {for (final w in words) w: _productIdsFor(w)};

    final result = <Recipe>[];
    for (var i = 0; i < _recipes.length; i++) {
      final title = _titles[i];
      final ids = _recipeIngredientIds[i];
      final matchesAll = words.every(
        (w) => title.contains(w) || productIds[w]!.any((id) => ids.contains(id)),
      );
      if (matchesAll) result.add(_recipes[i]);
    }
    return result;
  }

  /// Catalog ids a typed [word] stands for. Its own names first; only when none of them
  /// contains the word, a word form ("буряка", "бурячок") is looked up in the catalog.
  Set<String> _productIdsFor(String word) {
    final ids = {
      for (final e in _catalog.entries)
        if (e.value.contains(word)) e.key,
    };
    if (ids.isNotEmpty) return ids;

    final best = matchCatalog(word, _catalog);
    if (best == null) return ids;
    final firstWord = _catalogFirstWord[best]!;
    if (firstWord.isEmpty) return ids;
    // Junk guard. If a recipe title holds the word, "борщ" would pull in every dish with
    // "борошно" unless the common start is at least 4 letters, so the bar is higher there.
    final titleHasWord = _titles.any((t) => t.contains(word));
    final accepted = titleHasWord
        ? _commonPrefix(word, firstWord) >= 4
        : _plausibleForm(word, firstWord);
    if (!accepted) return ids;

    return {
      for (final e in _catalogFirstWord.entries)
        if (e.value == firstWord) e.key,
    };
  }
}
