import '../../own_recipes/domain/recipe_text.dart';
import 'ingredient.dart';

/// Words a step uses for a product when the first word of its catalog name is not enough.
/// An entry replaces the default head word.
const _headOverrides = <String, List<String>>{
  'tomato_paste': ['паста'],
  'chicken_breast': ['курка', 'курятина', 'філе', 'грудка'],
  'chicken_fillet': ['філе', 'курка', 'курятина'],
  'chicken_drumsticks': ['гомілки', 'курка'],
  'bay_leaf': ['лавровий', 'лаврушка'],
  'egg_noodles': ['локшина'],
  'instant_noodles': ['локшина'],
  'oats': ['пластівці'],
  'cauliflower': ['капуста'],
  'mushrooms': ['печериці', 'гриби'],
  'frozen_peas': ['горошок', 'горох'],
  'green_peas': ['горошок', 'горох'],
  'lasagna_sheets': ['листи'],
};

final _separators = RegExp(r"[^\p{L}']+", unicode: true);

List<String> _tokens(String text) => text
    .toLowerCase()
    .replaceAll('’', "'")
    .replaceAll('\u02BC', "'")
    .split(_separators)
    .where((t) => t.isNotEmpty)
    .toList();

/// Whether [token] is a form of the single word [word].
bool _isForm(String token, String word) => matchCatalog(token, {'word': word}) != null;

class _Line {
  _Line(this.line, String name, List<String>? override)
      : words = _tokens(name),
        heads = override ?? _tokens(name).take(1).toList();

  final RecipeIngredient line;
  final List<String> words;
  final List<String> heads;

  /// The head word [token] is a form of, or null.
  String? headFor(String token) {
    for (final head in heads) {
      if (_isForm(token, head)) return head;
    }
    return null;
  }
}

/// The [lines] of a recipe whose product is mentioned in [stepText], ordered by the first
/// mention. [names] are catalog names by ingredient id.
List<RecipeIngredient> stepIngredients(
  String stepText,
  List<RecipeIngredient> lines,
  Map<String, String> names,
) {
  final known = [
    for (final line in lines)
      if (names[line.ingredientId] case final name?) _Line(line, name, _headOverrides[line.ingredientId]),
  ];
  final tokens = _tokens(stepText);
  final found = <RecipeIngredient>[];
  for (var i = 0; i < tokens.length; i++) {
    final matches = <(_Line, String)>[
      for (final l in known)
        if (l.headFor(tokens[i]) case final head?) (l, head),
    ];
    if (matches.isEmpty) continue;
    for (final l in _resolve(matches, tokens, i)) {
      if (!found.contains(l.line)) found.add(l.line);
    }
  }
  return found;
}

/// Chooses among the lines one token fits.
List<_Line> _resolve(List<(_Line, String)> matches, List<String> tokens, int i) {
  final all = [for (final (l, _) in matches) l];
  if (all.length == 1) return all;
  final neighbours = [
    if (i > 0) tokens[i - 1],
    if (i + 1 < tokens.length) tokens[i + 1],
  ];
  // Another word of the name stands next to the token ("зелену цибулю").
  final described = [
    for (final (l, head) in matches)
      if (l.words.any((w) => w != head && neighbours.any((n) => _isForm(n, w)))) l,
  ];
  if (described.isNotEmpty) return described;
  // The plain product wins over the described ones ("Цибуля" over "Цибуля зелена").
  final plain = [
    for (final l in all)
      if (l.words.length == 1 && _isForm(tokens[i], l.words.single)) l,
  ];
  return plain.isNotEmpty ? plain : all;
}
