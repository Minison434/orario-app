import '../../../core/units/quantity.dart';
import '../../recipes/domain/ingredient.dart';
import '../domain/known_products.dart';
import '../domain/own_recipe.dart';
import '../domain/recipe_page.dart';
import '../domain/recipe_text.dart';

/// One ingredient of a recipe that is not saved yet.
class DraftLine {
  DraftLine({required this.id, required this.name, required this.amount, required this.unit, String? written})
      : written = written ?? name;

  /// A catalog id, or an id with [customPrefix].
  final String id;
  final String name;

  /// The name as the page or the text had it (kept when another product is chosen).
  final String written;
  final double amount;
  final Unit unit;

  bool get matched => !id.startsWith(customPrefix);

  /// A product of the known-products dictionary (no price, data from the dictionary).
  bool get known => id.startsWith(knownPrefix);
}

/// A recipe read from a link or a text, before the person saves it.
class RecipeDraft {
  RecipeDraft({
    required this.id,
    required this.source,
    this.title = '',
    this.servings,
    this.minutes,
    List<DraftLine>? lines,
    this.steps = const [],
    this.skipped = const [],
    this.video,
    this.rawText,
  }) : lines = lines ?? [];

  /// [names] maps catalog ids to their names.
  factory RecipeDraft.fromPage(
    RecipePage page,
    Map<String, String> names, {
    required String id,
    KnownProducts known = const KnownProducts(),
  }) {
    final url = page.source.toString();
    return RecipeDraft(
      id: id,
      source: RecipeSource(SourceKind.site, url: page.source.scheme == 'https' ? url : null),
      title: page.recipe.title ?? '',
      servings: page.servings,
      minutes: page.minutes,
      lines: _lines(page.recipe.lines, names, known),
      steps: page.recipe.steps,
      skipped: page.recipe.skipped,
    );
  }

  factory RecipeDraft.fromText(
    ImportedRecipe recipe,
    Map<String, String> names, {
    required String id,
    required String rawText,
    String? video,
    KnownProducts known = const KnownProducts(),
  }) =>
      RecipeDraft(
        id: id,
        source: video == null ? const RecipeSource(SourceKind.text) : RecipeSource(SourceKind.video, url: video),
        title: recipe.title ?? '',
        lines: _lines(recipe.lines, names, known),
        steps: recipe.steps,
        skipped: recipe.skipped,
        video: video,
        rawText: rawText,
      );

  factory RecipeDraft.video(String link, {required String id}) =>
      RecipeDraft(id: id, source: RecipeSource(SourceKind.video, url: link), video: link);

  static List<DraftLine> _lines(List<ImportedLine> lines, Map<String, String> names, KnownProducts known) {
    final stamp = DateTime.now().microsecondsSinceEpoch;
    return [
      for (final (i, l) in lines.indexed)
        if (names[l.ingredientId] case final String catalogName)
          DraftLine(id: l.ingredientId!, name: catalogName, written: l.name, amount: l.amount, unit: l.unit)
        else if (known.find(l.name) case final Ingredient product)
          DraftLine(id: '$knownPrefix${product.id}', name: product.name, written: l.name, amount: l.amount, unit: l.unit)
        else
          DraftLine(id: '$customPrefix$stamp$i', name: l.name, amount: l.amount, unit: l.unit),
    ];
  }

  /// The id the own recipe will have, so that saving twice replaces it.
  final String id;
  final RecipeSource source;
  final String title;

  /// Null when the source did not say.
  final int? servings;
  final int? minutes;
  final List<DraftLine> lines;
  final List<String> steps;
  final List<String> skipped;
  final String? video;
  final String? rawText;

  static const defaultServings = 4;
  static const defaultMinutes = 30;

  OwnRecipe toOwnRecipe() => OwnRecipe(
        id: id,
        title: title.trim(),
        servings: servings ?? defaultServings,
        minutes: minutes ?? defaultMinutes,
        lines: [for (final l in lines) OwnLine(ingredientId: l.id, amount: l.amount, unit: l.unit)],
        steps: steps,
        customs: {
          for (final l in lines)
            if (!l.matched) l.id: l.name,
        },
        source: source,
        videoUrl: video,
        skipped: capSkipped(skipped),
      );
}
