import 'dart:convert';

/// Most collections a person can make.
const maxCollections = 50;

/// Most recipes one collection can hold.
const maxRecipesPerCollection = 500;

/// Longest collection name, in characters (runes).
const maxCollectionNameLength = 40;

/// Longest recipe id accepted.
const maxRecipeIdLength = 80;

/// Number of colours a collection can use (indexes 0..7).
const collectionColorCount = 8;

/// Colour used when the stored value is missing or unknown.
const defaultCollectionColor = 0;

/// Icon keys a collection can use.
const collectionIconKeys = <String>[
  'book',
  'heart',
  'star',
  'soup',
  'salad',
  'cake',
  'breakfast',
  'fire',
];

/// Icon used when the stored value is missing or unknown.
const defaultCollectionIcon = 'book';

const _formatVersion = 1;

/// Returns [v] when it is a valid colour index, otherwise [defaultCollectionColor].
int normalizeColor(Object? v) =>
    v is int && v >= 0 && v < collectionColorCount ? v : defaultCollectionColor;

/// Returns [v] when it is a known icon key, otherwise [defaultCollectionIcon].
String normalizeIcon(Object? v) =>
    v is String && collectionIconKeys.contains(v) ? v : defaultCollectionIcon;

/// A named group of recipes. Immutable: every change returns a new object.
final class RecipeCollection {
  /// Creates a collection; [recipeIds] is copied and kept unmodifiable.
  RecipeCollection({
    required this.id,
    required this.name,
    required this.color,
    required this.icon,
    required List<String> recipeIds,
    required this.createdAt,
  }) : recipeIds = List.unmodifiable(recipeIds);

  /// Stable id, e.g. `col_1734000000000000`.
  final String id;

  /// Trimmed display name.
  final String name;

  /// Colour index, 0..[collectionColorCount] - 1.
  final int color;

  /// Icon key from [collectionIconKeys].
  final String icon;

  /// Recipe ids, newest first. Unmodifiable.
  final List<String> recipeIds;

  /// When the collection was made.
  final DateTime createdAt;

  /// Copy with the given fields replaced; the id and createdAt stay.
  RecipeCollection copyWith({
    String? name,
    int? color,
    String? icon,
    List<String>? recipeIds,
  }) =>
      RecipeCollection(
        id: id,
        name: name ?? this.name,
        color: color ?? this.color,
        icon: icon ?? this.icon,
        recipeIds: recipeIds ?? this.recipeIds,
        createdAt: createdAt,
      );
}

/// Why a collection operation was refused.
enum CollectionError {
  emptyName,
  nameTooLong,
  duplicateName,
  tooManyCollections,
  collectionFull,
  notFound,
  invalidRecipe,
}

/// Outcome of a collection operation.
sealed class CollectionResult {
  const CollectionResult();
}

/// The operation succeeded. [collections] is the same instance as the input when nothing changed.
final class CollectionOk extends CollectionResult {
  const CollectionOk(this.collections);

  /// The resulting list, newest collection last.
  final List<RecipeCollection> collections;
}

/// The operation was refused with [error]; nothing changed.
final class CollectionFailure extends CollectionResult {
  const CollectionFailure(this.error);

  /// The reason for the refusal.
  final CollectionError error;
}

/// Name rules: trimmed, not empty, at most 40 characters, unique ignoring case.
CollectionError? _checkName(
  List<RecipeCollection> all,
  String name, {
  String? exceptId,
}) {
  if (name.isEmpty) return CollectionError.emptyName;
  if (name.runes.length > maxCollectionNameLength) {
    return CollectionError.nameTooLong;
  }
  final lower = name.toLowerCase();
  for (final c in all) {
    if (c.id != exceptId && c.name.toLowerCase() == lower) {
      return CollectionError.duplicateName;
    }
  }
  return null;
}

int _indexOf(List<RecipeCollection> all, String id) =>
    all.indexWhere((c) => c.id == id);

/// Moves the item at [from] to [newIndex] (final position, clamped). Null when nothing moves.
List<T>? _moved<T>(List<T> items, int from, int newIndex) {
  final last = items.length - 1;
  final target = newIndex < 0 ? 0 : (newIndex > last ? last : newIndex);
  if (target == from) return null;
  final next = [...items];
  final item = next.removeAt(from);
  next.insert(target, item);
  return next;
}

/// Makes a new collection at the end of [all]. Colour and icon are normalized.
CollectionResult createCollection(
  List<RecipeCollection> all, {
  required String id,
  required String name,
  required DateTime createdAt,
  int color = defaultCollectionColor,
  String icon = defaultCollectionIcon,
}) {
  final trimmed = name.trim();
  final error = _checkName(all, trimmed);
  if (error != null) return CollectionFailure(error);
  if (all.length >= maxCollections) {
    return const CollectionFailure(CollectionError.tooManyCollections);
  }
  return CollectionOk([
    ...all,
    RecipeCollection(
      id: id,
      name: trimmed,
      color: normalizeColor(color),
      icon: normalizeIcon(icon),
      recipeIds: const [],
      createdAt: createdAt,
    ),
  ]);
}

/// Renames the collection [id]. Its own name may come back in another case.
CollectionResult renameCollection(
  List<RecipeCollection> all,
  String id,
  String name,
) {
  final i = _indexOf(all, id);
  if (i < 0) return const CollectionFailure(CollectionError.notFound);
  final trimmed = name.trim();
  final error = _checkName(all, trimmed, exceptId: id);
  if (error != null) return CollectionFailure(error);
  if (all[i].name == trimmed) return CollectionOk(all);
  final next = [...all];
  next[i] = all[i].copyWith(name: trimmed);
  return CollectionOk(next);
}

/// Changes colour and/or icon. A null argument keeps the current value; an unknown one becomes the default.
CollectionResult changeCollectionLook(
  List<RecipeCollection> all,
  String id, {
  int? color,
  String? icon,
}) {
  final i = _indexOf(all, id);
  if (i < 0) return const CollectionFailure(CollectionError.notFound);
  final current = all[i];
  final newColor = color == null ? current.color : normalizeColor(color);
  final newIcon = icon == null ? current.icon : normalizeIcon(icon);
  if (newColor == current.color && newIcon == current.icon) {
    return CollectionOk(all);
  }
  final next = [...all];
  next[i] = current.copyWith(color: newColor, icon: newIcon);
  return CollectionOk(next);
}

/// Deletes the collection [id]. Recipes stay in the catalog.
CollectionResult deleteCollection(List<RecipeCollection> all, String id) {
  final i = _indexOf(all, id);
  if (i < 0) return const CollectionFailure(CollectionError.notFound);
  return CollectionOk([...all]..removeAt(i));
}

/// Puts [recipeId] at the top of collection [id]. Adding a recipe already there changes nothing.
CollectionResult addRecipe(
  List<RecipeCollection> all,
  String id,
  String recipeId,
) {
  final i = _indexOf(all, id);
  if (i < 0) return const CollectionFailure(CollectionError.notFound);
  if (recipeId.isEmpty || recipeId.length > maxRecipeIdLength) {
    return const CollectionFailure(CollectionError.invalidRecipe);
  }
  final current = all[i];
  if (current.recipeIds.contains(recipeId)) return CollectionOk(all);
  if (current.recipeIds.length >= maxRecipesPerCollection) {
    return const CollectionFailure(CollectionError.collectionFull);
  }
  final next = [...all];
  next[i] = current.copyWith(recipeIds: [recipeId, ...current.recipeIds]);
  return CollectionOk(next);
}

/// Takes [recipeId] out of collection [id]. A recipe that is not there changes nothing.
CollectionResult removeRecipe(
  List<RecipeCollection> all,
  String id,
  String recipeId,
) {
  final i = _indexOf(all, id);
  if (i < 0) return const CollectionFailure(CollectionError.notFound);
  final current = all[i];
  if (!current.recipeIds.contains(recipeId)) return CollectionOk(all);
  final next = [...all];
  next[i] = current.copyWith(
    recipeIds: current.recipeIds.where((r) => r != recipeId).toList(),
  );
  return CollectionOk(next);
}

/// Moves collection [id] to [newIndex] (final position, clamped).
CollectionResult moveCollection(
  List<RecipeCollection> all,
  String id,
  int newIndex,
) {
  final i = _indexOf(all, id);
  if (i < 0) return const CollectionFailure(CollectionError.notFound);
  return CollectionOk(_moved(all, i, newIndex) ?? all);
}

/// Moves [recipeId] inside collection [id] to [newIndex] (final position, clamped).
CollectionResult moveRecipe(
  List<RecipeCollection> all,
  String id,
  String recipeId,
  int newIndex,
) {
  final i = _indexOf(all, id);
  if (i < 0) return const CollectionFailure(CollectionError.notFound);
  final current = all[i];
  final from = current.recipeIds.indexOf(recipeId);
  if (from < 0) return const CollectionFailure(CollectionError.notFound);
  final moved = _moved(current.recipeIds, from, newIndex);
  if (moved == null) return CollectionOk(all);
  final next = [...all];
  next[i] = current.copyWith(recipeIds: moved);
  return CollectionOk(next);
}

/// Drops [recipeId] from every collection. Returns [all] itself when none contained it.
List<RecipeCollection> removeRecipeEverywhere(
  List<RecipeCollection> all,
  String recipeId,
) {
  if (!all.any((c) => c.recipeIds.contains(recipeId))) return all;
  return [
    for (final c in all)
      if (c.recipeIds.contains(recipeId))
        c.copyWith(
          recipeIds: c.recipeIds.where((r) => r != recipeId).toList(),
        )
      else
        c,
  ];
}

/// Serializes the collections as version 1 JSON.
String encodeCollections(List<RecipeCollection> list) => jsonEncode({
      'version': _formatVersion,
      'collections': [
        for (final c in list)
          {
            'id': c.id,
            'name': c.name,
            'color': c.color,
            'icon': c.icon,
            'recipes': c.recipeIds,
            'created': c.createdAt.toIso8601String(),
          },
      ],
    });

/// Reads collections from JSON. Damaged parts are skipped, the rest is kept.
List<RecipeCollection> decodeCollections(String? source) {
  if (source == null) return const [];
  final raw = _tryJson(source);
  if (raw is! Map<String, Object?>) return const [];
  if (raw['version'] != _formatVersion) return const [];
  final records = raw['collections'];
  if (records is! List<Object?>) return const [];

  final result = <RecipeCollection>[];
  for (final record in records) {
    if (result.length >= maxCollections) break;
    if (record is! Map<String, Object?>) continue;
    final id = record['id'];
    if (id is! String || id.isEmpty || id.length > maxRecipeIdLength) continue;
    if (result.any((c) => c.id == id)) continue;
    final name = record['name'];
    if (name is! String) continue;
    final trimmed = name.trim();
    if (_checkName(result, trimmed) != null) continue;
    result.add(
      RecipeCollection(
        id: id,
        name: trimmed,
        color: normalizeColor(record['color']),
        icon: normalizeIcon(record['icon']),
        recipeIds: _decodeRecipes(record['recipes']),
        createdAt: _decodeDate(record['created']),
      ),
    );
  }
  return result;
}

/// True when [raw] decodes with no record, recipe id or other part dropped.
bool isCollectionsIntact(String raw) {
  try {
    final root = jsonDecode(raw);
    if (root is! Map<String, Object?>) return false;
    final records = root['collections'];
    if (records is! List<Object?>) return false;
    final decoded = decodeCollections(raw);
    if (decoded.length != records.length) return false;
    for (var i = 0; i < records.length; i++) {
      final record = records[i];
      if (record is! Map<String, Object?>) return false;
      final recipes = record['recipes'];
      if (recipes is! List<Object?>) return false;
      if (decoded[i].recipeIds.length != recipes.length) return false;
    }
    return true;
  } catch (_) {
    return false;
  }
}

Object? _tryJson(String source) {
  try {
    return jsonDecode(source);
  } on FormatException {
    return null;
  }
}

List<String> _decodeRecipes(Object? value) {
  if (value is! List<Object?>) return const [];
  final seen = <String>{};
  final recipes = <String>[];
  for (final r in value) {
    if (recipes.length >= maxRecipesPerCollection) break;
    if (r is String &&
        r.isNotEmpty &&
        r.length <= maxRecipeIdLength &&
        seen.add(r)) {
      recipes.add(r);
    }
  }
  return recipes;
}

DateTime _decodeDate(Object? value) =>
    (value is String ? DateTime.tryParse(value) : null) ??
    DateTime.fromMillisecondsSinceEpoch(0);
