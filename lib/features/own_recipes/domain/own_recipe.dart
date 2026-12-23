import 'dart:convert';

import '../../../core/l10n/s_own.dart';
import '../../../core/l10n/s_s7.dart';
import '../../../core/units/quantity.dart';
import '../../planner/domain/meal_plan.dart';
import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';
import '../../recipes/domain/storage.dart';

export '../../recipes/domain/recipe.dart' show OwnVessel;

const maxOwnRecipes = 100;
const maxTitleLength = 60;
const maxStepLength = 500;
const maxSteps = 30;
const maxLines = 40;
const maxSkippedLines = 50, maxSkippedLength = 200;

/// The unread import lines as they are kept: trimmed, without empty ones, each cut to
/// [maxSkippedLength]. Over [maxSkippedLines], the last one says how many are not shown.
List<String> capSkipped(Iterable<String> lines) {
  final clean = [
    for (final line in lines.map((l) => l.trim()))
      if (line.isNotEmpty) line.length <= maxSkippedLength ? line : line.substring(0, maxSkippedLength),
  ];
  if (clean.length <= maxSkippedLines) return clean;
  const shown = maxSkippedLines - 1;
  return [...clean.take(shown), SS7.linesNotShown(clean.length - shown)];
}

/// The pictures to choose from for a recipe of one's own (no photos yet).
const ownEmojis = ['🍲', '🍝', '🍛', '🥘', '🍳', '🥗', '🥪', '🌯', '🍕', '🍔', '🥟', '🍰', '🥞', '🍚', '🐟', '🍗'];

/// Ids of the products that are not in the catalog start with this.
const customPrefix = 'own_p_';

/// One ingredient of a recipe of one's own.
class OwnLine {
  const OwnLine({required this.ingredientId, required this.amount, required this.unit});

  /// A catalog id, or an id with [customPrefix] for a product of one's own.
  final String ingredientId;
  final double amount;
  final Unit unit;

  bool get isCustom => ingredientId.startsWith(customPrefix);
}

/// Where the recipe came from, as the person said it.
enum SourceKind { site, video, text, manual }

class RecipeSource {
  const RecipeSource(this.kind, {this.url});

  final SourceKind kind;
  final String? url;
}

/// A recipe written by the person: kept on the device, shown like the others.
class OwnRecipe {
  const OwnRecipe({
    required this.id,
    required this.title,
    required this.servings,
    required this.minutes,
    required this.lines,
    required this.steps,
    this.emoji = '🍲',
    this.storage,
    this.videoUrl,
    this.customs = const {},
    this.photo,
    this.meals,
    this.source,
    this.createdAt,
    this.vessel,
    this.skipped = const [],
  });

  /// Always starts with `own_`, so it cannot clash with the bundled recipes.
  final String id;
  final String title;
  final int servings;
  final int minutes;
  final List<OwnLine> lines;
  final List<String> steps;
  final String emoji;
  final Storage? storage;

  /// A link to a video (for example TikTok): opened in the browser, never downloaded.
  final String? videoUrl;

  /// Names of the products that are not in the catalog, by their ids.
  final Map<String, String> customs;

  /// The file name of the photo in the private folder of the app (not a path, so
  /// it survives when the app is updated or moved); null when there is none.
  final String? photo;

  /// When the dish is eaten, as said by the person; null when not said, empty when none.
  final Set<MealType>? meals;

  /// Where the recipe came from; null when not said.
  final RecipeSource? source;

  /// When the recipe was first saved; null for an old recipe.
  final DateTime? createdAt;

  /// What the dish is cooked or served in; null when not said.
  final OwnVessel? vessel;

  /// Lines of the import that could not be read; their allergens are not checked.
  final List<String> skipped;

  /// Problem text of [validateOwnRecipe], or null when the recipe passes the check.
  String? get problem => validateOwnRecipe(
        title: title,
        servings: servings,
        minutes: minutes,
        lines: lines,
        steps: steps,
        videoUrl: videoUrl,
      );

  /// A saved recipe that no longer passes the check (kept, shown with a mark).
  bool get needsFix => problem != null;

  OwnRecipe withPhoto(String? name) => OwnRecipe(
        id: id,
        title: title,
        servings: servings,
        minutes: minutes,
        lines: lines,
        steps: steps,
        emoji: emoji,
        storage: storage,
        videoUrl: videoUrl,
        customs: customs,
        photo: name,
        meals: meals,
        source: source,
        createdAt: createdAt,
        vessel: vessel,
        skipped: skipped,
      );

  OwnRecipe withCreatedAt(DateTime at) => OwnRecipe(
        id: id,
        title: title,
        servings: servings,
        minutes: minutes,
        lines: lines,
        steps: steps,
        emoji: emoji,
        storage: storage,
        videoUrl: videoUrl,
        customs: customs,
        photo: photo,
        meals: meals,
        source: source,
        createdAt: at,
        vessel: vessel,
        skipped: skipped,
      );

  /// This recipe (the edited one) with meals, source, createdAt and vessel taken
  /// from [old] where they are null here. The photo and the rest are from this one.
  OwnRecipe keeping(OwnRecipe old) => OwnRecipe(
        id: id,
        title: title,
        servings: servings,
        minutes: minutes,
        lines: lines,
        steps: steps,
        emoji: emoji,
        storage: storage,
        videoUrl: videoUrl,
        customs: customs,
        photo: photo,
        meals: meals ?? old.meals,
        source: source ?? old.source,
        createdAt: createdAt ?? old.createdAt,
        vessel: vessel ?? old.vessel,
        skipped: skipped,
      );

  /// The same recipe as the app's own [Recipe], so that price, calories,
  /// planner, family and shopping work without changes.
  /// Safe for a recipe that fails the check: never throws.
  Recipe toRecipe({String? photoDir}) {
    final ingredients = [
      for (final l in lines)
        if (l.amount.isFinite && l.amount > 0)
          RecipeIngredient(
            ingredientId: l.ingredientId,
            quantity: Quantity.of(l.amount, l.unit),
            displayUnit: l.unit,
          ),
    ];
    final url = videoUrl;
    return Recipe(
      id: id,
      title: title,
      servings: servings < 1 ? 1 : servings,
      minutes: minutes < 0 ? 0 : minutes,
      ingredients: ingredients,
      steps: steps,
      categories: [if (storage != null) RecipeCategory.prep],
      storage: storage,
      emoji: emoji,
      videoUrl: url != null && isValidVideoUrl(url) ? url : null,
      isOwn: true,
      hasUnreadLines: skipped.isNotEmpty,
      vessel: vessel,
      photoPath: photo != null && photoDir != null ? '$photoDir/$photo' : null,
      meals: ingredients.isEmpty ? const {} : (meals ?? const {}),
    );
  }

  /// The products of [customs] as catalog entries (no price, no calories).
  List<Ingredient> customIngredients() => [
        for (final e in customs.entries) Ingredient(id: e.key, name: e.value, aisle: Aisle.other, allergensKnown: false),
      ];
}

/// Why a recipe cannot be saved yet, or null when it is fine. The text is
/// meant for the person.
String? validateOwnRecipe({
  required String title,
  required int servings,
  required int minutes,
  required List<OwnLine> lines,
  required List<String> steps,
  String? videoUrl,
}) {
  final t = title.trim();
  if (t.length < 2) return SOwn.titleShort;
  if (t.length > maxTitleLength) return SOwn.titleTooLong(maxTitleLength);
  if (servings < 1 || servings > 20) return SOwn.servingsRange(20);
  if (minutes < 1 || minutes > 600) return SOwn.minutesRange(600);
  if (lines.isEmpty) return SOwn.noLines;
  if (lines.length > maxLines) return SOwn.tooManyLines(maxLines);
  if (lines.any((l) => !(l.amount > 0) || l.amount > 100000)) {
    return SOwn.lineAmount;
  }
  final cleanSteps = steps.map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
  if (cleanSteps.isEmpty) return SOwn.noSteps;
  if (cleanSteps.length > maxSteps) return SOwn.tooManySteps(maxSteps);
  if (cleanSteps.any((s) => s.length > maxStepLength)) return SOwn.stepTooLong(maxStepLength);
  if (videoUrl != null && videoUrl.trim().isNotEmpty && !isValidVideoUrl(videoUrl)) {
    return SOwn.videoNotHttps;
  }
  return null;
}

/// Only secure web links are accepted (opened in the browser).
bool isValidVideoUrl(String url) {
  final uri = Uri.tryParse(url.trim());
  return uri != null && uri.scheme == 'https' && uri.host.contains('.') && uri.host.length >= 4;
}

String encodeOwnRecipes(List<OwnRecipe> list) => jsonEncode([
      for (final r in list)
        {
          'id': r.id,
          'title': r.title,
          'servings': r.servings,
          'minutes': r.minutes,
          'emoji': r.emoji,
          'lines': [
            for (final l in r.lines) {'id': l.ingredientId, 'amount': l.amount, 'unit': l.unit.name},
          ],
          'steps': r.steps,
          if (r.storage != null)
            'storage': {
              'fridge': r.storage!.fridgeDays,
              if (r.storage!.freezerDays != null) 'freezer': r.storage!.freezerDays,
            },
          if (r.videoUrl != null && r.videoUrl!.isNotEmpty) 'video': r.videoUrl,
          if (r.customs.isNotEmpty) 'customs': r.customs,
          if (r.photo != null) 'photo': r.photo,
          if (r.meals != null) 'meals': [for (final m in r.meals!) m.name],
          if (r.source != null)
            'source': {
              'kind': r.source!.kind.name,
              if (r.source!.url != null) 'url': r.source!.url,
            },
          if (r.createdAt != null) 'created': r.createdAt!.toIso8601String(),
          if (r.vessel != null) 'vessel': r.vessel!.name,
          if (r.skipped.isNotEmpty) 'skipped': r.skipped,
        },
    ]);

String? _safePhoto(String? name) =>
    name != null && RegExp(r"^[A-Za-z0-9_]{1,80}[.](jpg|png)$").hasMatch(name) ? name : null;

/// The value of [name] among [values], or null when there is no such name.
T? _byName<T extends Enum>(List<T> values, Object? name) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return null;
}

/// Reads one saved recipe. Throws when it cannot be read or is not an own recipe.
OwnRecipe _readOne(Object? raw) {
  final m = raw as Map<String, dynamic>;
  final id = m['id'] as String;
  if (!id.startsWith('own_')) throw const FormatException('not an own recipe');
  final lines = [
    for (final l in m['lines'] as List<dynamic>)
      OwnLine(
        ingredientId: (l as Map<String, dynamic>)['id'] as String,
        // A non-finite amount (for example 1e999) is read as zero.
        amount: _finite((l['amount'] as num).toDouble()),
        unit: Unit.values.byName(l['unit'] as String),
      ),
  ];
  final storage = m['storage'] as Map<String, dynamic>?;

  Set<MealType>? meals;
  final mealsRaw = m['meals'];
  if (mealsRaw is List) {
    meals = {};
    for (final n in mealsRaw) {
      final meal = _byName(MealType.values, n);
      if (meal != null) meals.add(meal);
    }
  }

  RecipeSource? source;
  final sourceRaw = m['source'];
  if (sourceRaw is Map) {
    final kind = _byName(SourceKind.values, sourceRaw['kind']);
    if (kind != null) {
      final url = sourceRaw['url'];
      source = RecipeSource(kind, url: url is String && isValidVideoUrl(url) ? url : null);
    }
  }

  final createdRaw = m['created'];
  final createdAt = createdRaw is String ? DateTime.tryParse(createdRaw) : null;

  final skippedRaw = m['skipped'];

  return OwnRecipe(
    id: id,
    title: m['title'] as String,
    servings: m['servings'] as int,
    minutes: m['minutes'] as int,
    emoji: (m['emoji'] as String?) ?? ownEmojis.first,
    lines: lines,
    steps: [for (final s in m['steps'] as List<dynamic>) s as String],
    storage: storage == null
        ? null
        : Storage(
            fridgeDays: (storage['fridge'] as int).clamp(1, 7),
            freezerDays: (storage['freezer'] as int?)?.clamp(14, 365),
          ),
    videoUrl: m['video'] as String?,
    customs: ((m['customs'] as Map<String, dynamic>?) ?? const {}).map((k, v) => MapEntry(k, v as String)),
    // A name that is not a plain file name (for example with a path) is ignored.
    photo: _safePhoto(m['photo'] as String?),
    meals: meals,
    source: source,
    createdAt: createdAt,
    vessel: _byName(OwnVessel.values, m['vessel']),
    // A broken value is ignored, never a reason to drop the recipe.
    skipped: skippedRaw is List ? skippedRaw.whereType<String>().toList() : const [],
  );
}

double _finite(double v) => v.isFinite ? v : 0;

/// Reads the saved recipes. A broken entry is skipped (and [damaged] is set),
/// never the whole list. An entry that only fails [validateOwnRecipe] is kept.
({List<OwnRecipe> recipes, bool damaged}) readOwnRecipes(String? json) {
  if (json == null || json.isEmpty) return (recipes: <OwnRecipe>[], damaged: false);
  Object? decoded;
  try {
    decoded = jsonDecode(json);
  } catch (_) {
    return (recipes: <OwnRecipe>[], damaged: true);
  }
  if (decoded is! List) return (recipes: <OwnRecipe>[], damaged: true);
  final result = <OwnRecipe>[];
  var damaged = false;
  for (final raw in decoded) {
    try {
      result.add(_readOne(raw));
    } catch (_) {
      damaged = true;
    }
  }
  return (recipes: result, damaged: damaged);
}
