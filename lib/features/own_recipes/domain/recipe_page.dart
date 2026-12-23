import 'dart:convert';

import '../../../core/units/quantity.dart';
import 'ingredient_line.dart';
import 'own_recipe.dart';
import 'recipe_microdata.dart';
import 'recipe_text.dart';

/// A recipe taken from a web page with schema.org markup, and the page it came from.
class RecipePage {
  const RecipePage({required this.recipe, required this.source, this.servings, this.minutes});

  final ImportedRecipe recipe;
  final Uri source;

  /// From 1 to 20, otherwise null.
  final int? servings;

  /// From 1 to 600, otherwise null.
  final int? minutes;
}

/// Reads the first schema.org Recipe with ingredients, skipped lines or steps from the ld+json blocks
/// of [html], else from its microdata. Returns null when the page has no such markup. Never throws.
RecipePage? parseRecipePage(String html, Uri source, Map<String, String> catalog) {
  try {
    for (final block in _ldJsonBlocks(html)) {
      final page = _findRecipe(block, 0, source, catalog);
      if (page != null) return page;
    }
    // No JSON-LD recipe: the microdata of the page is the fallback.
    final micro = microdataRecipe(html);
    return micro == null ? null : _pageOf(micro, source, catalog);
  } on Object {
    return null;
  }
}

const _maxDepth = 20;

final _ldJsonScript = RegExp(
  r'''<script\b[^>]*\btype\s*=\s*["']?application/ld\+json["']?[^>]*>(.*?)</script\s*>''',
  caseSensitive: false,
  dotAll: true,
);

final _controlChar = RegExp(r'[\x00-\x1f]');

List<Object?> _ldJsonBlocks(String html) {
  final blocks = <Object?>[];
  for (final m in _ldJsonScript.allMatches(html)) {
    final value = _decodeJson(_stripWrappers(m.group(1)!));
    if (value != null) blocks.add(value);
  }
  return blocks;
}

/// Removes the comment and CDATA wrappers around a block body.
String _stripWrappers(String raw) {
  var s = raw.trim();
  for (final p in const ['//<![CDATA[', '<![CDATA[', '<!--']) {
    if (s.startsWith(p)) {
      s = s.substring(p.length);
      break;
    }
  }
  for (final p in const ['//]]>', ']]>', '-->']) {
    if (s.endsWith(p)) {
      s = s.substring(0, s.length - p.length);
      break;
    }
  }
  return s.trim();
}

/// Decodes a block; a second try replaces control characters (raw line breaks inside strings).
/// Null when the block is still broken, so only this block is skipped.
Object? _decodeJson(String body) {
  try {
    return jsonDecode(body);
  } on Object {
    try {
      return jsonDecode(body.replaceAll(_controlChar, ' '));
    } on Object {
      return null;
    }
  }
}

/// Walks every map and list of a block in order; the first recipe node that gives something wins.
RecipePage? _findRecipe(Object? node, int depth, Uri source, Map<String, String> catalog) {
  if (depth > _maxDepth) return null;
  if (node is Map<String, dynamic>) {
    if (_hasType(node['@type'], 'Recipe')) {
      final page = _pageOf(node, source, catalog);
      if (page != null) return page;
    }
    for (final child in node.values) {
      final page = _findRecipe(child, depth + 1, source, catalog);
      if (page != null) return page;
    }
  } else if (node is List<dynamic>) {
    for (final child in node) {
      final page = _findRecipe(child, depth + 1, source, catalog);
      if (page != null) return page;
    }
  }
  return null;
}

/// Whether @type is [name] (alone or in a list), written in any of the usual forms.
bool _hasType(Object? type, String name) {
  final names = {name, 'schema:$name', 'http://schema.org/$name', 'https://schema.org/$name'};
  if (type is String) return names.contains(type);
  if (type is List<dynamic>) return type.any((t) => t is String && names.contains(t));
  return false;
}

RecipePage? _pageOf(Map<String, dynamic> node, Uri source, Map<String, String> catalog) {
  final lines = <ImportedLine>[];
  final skipped = <String>[];
  final water = <String>[];
  for (final line in _lineList(node['recipeIngredient'] ?? node['ingredients'])) {
    _addIngredient(line, catalog, lines, skipped, water);
  }

  final steps = <String>[];
  final instructions = node['recipeInstructions'];
  if (instructions is String) {
    for (final line in _cleanLines(instructions)) {
      _addStep(line, steps);
    }
  } else {
    _collectSteps(instructions, steps, 0);
  }
  final allSteps = withWaterStep(steps, water, skipped);

  if (lines.isEmpty && skipped.isEmpty && allSteps.isEmpty) return null;
  return RecipePage(
    recipe: ImportedRecipe(title: _title(node['name']), lines: lines, steps: allSteps, skipped: capSkipped(skipped)),
    source: source,
    servings: _servings(node['recipeYield']),
    minutes: _minutes(node),
  );
}

// ---- text ----

const _named = <String, String>{
  'amp': '&',
  'lt': '<',
  'gt': '>',
  'quot': '"',
  'apos': "'",
  'nbsp': ' ',
  'ndash': '–',
  'mdash': '—',
  'hellip': '…',
  'deg': '°',
  'frac12': '½',
  'frac14': '¼',
  'frac34': '¾',
  'laquo': '«',
  'raquo': '»',
  'rsquo': '’',
  'lsquo': '‘',
  'ldquo': '“',
  'rdquo': '”',
  'times': '×',
};

final _entity = RegExp(r'&(#[0-9]+|#[xX][0-9a-fA-F]+|[a-zA-Z][a-zA-Z0-9]*);');
final _brTag = RegExp(r'<br\s*/?>', caseSensitive: false);
final _blockEnd = RegExp(r'</(?:p|li|div)\s*>', caseSensitive: false);
final _anyTag = RegExp(r'</?[a-zA-Z][^>]*>');
final _spaces = RegExp(r'[ \t\u00a0]+');
final _stepMarker = RegExp(r'^(?:\d+[.)]|[-•*–—])\s+');

String _decodeEntities(String s) => s.replaceAllMapped(_entity, (m) {
      final body = m.group(1)!;
      if (body.startsWith('#')) {
        final hex = body.length > 1 && (body[1] == 'x' || body[1] == 'X');
        final code = int.tryParse(hex ? body.substring(2) : body.substring(1), radix: hex ? 16 : 10);
        if (code == null || code > 0x10FFFF) return m.group(0)!;
        return String.fromCharCode(code);
      }
      return _named[body] ?? m.group(0)!;
    });

/// Entities decoded, tags turned into line breaks or dropped, entities decoded once more,
/// spaces collapsed. Lines are trimmed and empty ones dropped.
String _cleanText(String raw) {
  var s = _decodeEntities(raw).replaceAll(_brTag, '\n').replaceAll(_blockEnd, '\n').replaceAll(_anyTag, '');
  s = _decodeEntities(s);
  return s.split('\n').map((l) => l.replaceAll(_spaces, ' ').trim()).where((l) => l.isNotEmpty).join('\n');
}

String _oneLine(String raw) => _cleanText(raw).replaceAll('\n', ' ').replaceAll(_spaces, ' ').trim();

List<String> _cleanLines(String raw) => _cleanText(raw).split('\n').where((l) => l.isNotEmpty).toList();

/// Lines of a string or of a list of strings (a non-string element is ignored).
List<String> _lineList(Object? v) {
  if (v is String) return _cleanLines(v);
  if (v is List<dynamic>) {
    return [
      for (final e in v)
        if (e is String) ..._cleanLines(e),
    ];
  }
  return const [];
}

String _cutTo(String s, int max) => s.length <= max ? s : s.substring(0, max);

String? _str(Object? v) => v is String ? v : null;

String? _title(Object? v) {
  final s = _str(v);
  if (s == null) return null;
  final t = _oneLine(s);
  if (t.isEmpty) return null;
  final cut = _cutTitle(t, maxTitleLength).trim();
  return cut.isEmpty ? null : cut;
}

final _titleTail = RegExp(r'[ \-–—:,;(«"]+$');

/// Cuts a title to [max] letters at the last space at or before [max], so that no word is broken
/// (a space right after the limit means the word is complete). Without a space it is a hard cut.
/// Separators left at the end ("Борщ -") are dropped.
String _cutTitle(String s, int max) {
  if (s.length <= max) return s;
  final space = s.lastIndexOf(' ', max);
  final cut = space > 0 ? s.substring(0, space) : s.substring(0, max);
  return cut.replaceFirst(_titleTail, '');
}

// ---- ingredients ----

final _fractionDigits = RegExp(r'(\d+)([½¼¾])');
const _fractions = {'½': '1/2', '¼': '1/4', '¾': '3/4'};

/// "1½" -> "1 1/2", "1¼" -> "1 1/4", "1¾" -> "1 3/4"; lone "¼" -> "1/4", "¾" -> "3/4" (lone "½" is left to the parser).
String _convertFractions(String s) => s
    .replaceAllMapped(_fractionDigits, (m) => '${m.group(1)} ${_fractions[m.group(2)!]}')
    .replaceAll('¼', '1/4')
    .replaceAll('¾', '3/4');

final _imperialLine = RegExp(
  r'^(?:\d+\s+\d+\s*/\s*\d+|\d+\s*/\s*\d+|\d+(?:[.,]\d+)?|½)\s*(?:cups?|oz|ounces?|lbs?|pounds?|drops?|pinch(?:es)?|dash)(?![a-z])',
  caseSensitive: false,
);

final _englishMetricLine = RegExp(
  r'^(\d+\s+\d+\s*/\s*\d+|\d+\s*/\s*\d+|\d+(?:[.,]\d+)?|½)\s*'
  r'(tablespoons|tablespoon|tbsp|teaspoons|teaspoon|tsp|liters|liter|litres|litre|l|grams|gram|g|kg|ml)'
  r'(?![a-z])\.?(?:\s+of(?=\s))?\s*',
  caseSensitive: false,
);

const _englishUnits = {
  'g': 'г',
  'gram': 'г',
  'grams': 'г',
  'kg': 'кг',
  'ml': 'мл',
  'l': 'л',
  'liter': 'л',
  'liters': 'л',
  'litre': 'л',
  'litres': 'л',
  'tbsp': 'ст. л.',
  'tablespoon': 'ст. л.',
  'tablespoons': 'ст. л.',
  'tsp': 'ч. л.',
  'teaspoon': 'ч. л.',
  'teaspoons': 'ч. л.',
};

/// "200 g flour" -> "200 г flour", "2 tbsp of oil" -> "2 ст. л. oil".
String _convertEnglishUnits(String s) {
  final m = _englishMetricLine.firstMatch(s);
  if (m == null) return s;
  final ukrainian = _englishUnits[m.group(2)!.toLowerCase()]!;
  return '${m.group(1)} $ukrainian ${s.substring(m.end)}';
}

Unit _unitFromCode(String code) => switch (code) {
      'g' => Unit.g,
      'ml' => Unit.ml,
      'tsp' => Unit.tsp,
      'tbsp' => Unit.tbsp,
      _ => Unit.pcs,
    };

/// Reads one ingredient line; a line that cannot be read goes to [skipped] as it was cleaned.
/// Water is not an ingredient: its amount goes to [water] (the water step) and the line is not kept.
void _addIngredient(
  String cleaned,
  Map<String, String> catalog,
  List<ImportedLine> lines,
  List<String> skipped,
  List<String> water,
) {
  final prepared = _convertFractions(cleaned);
  if (_imperialLine.hasMatch(prepared)) {
    skipped.add(cleaned);
    return;
  }
  final parsed = parseIngredientLine(_convertEnglishUnits(prepared));
  if (parsed == null) {
    skipped.add(cleaned);
    return;
  }
  if (isWater(parsed.name)) {
    water.add(waterAmountText(parsed.amount, parsed.unit));
    return;
  }
  if (lines.length >= maxLines) {
    skipped.add(cleaned);
    return;
  }
  lines.add(ImportedLine(
    name: parsed.name,
    amount: parsed.amount,
    unit: _unitFromCode(parsed.unit),
    ingredientId: matchCatalog(parsed.name, catalog),
  ));
}

// ---- steps ----

/// Walks instructions: strings, lists, HowToStep, HowToSection / ItemList (itemListElement), ListItem (item).
void _collectSteps(Object? node, List<String> out, int depth) {
  if (depth > _maxDepth) return;
  if (node is String) {
    _addStep(node, out);
  } else if (node is List<dynamic>) {
    for (final e in node) {
      _collectSteps(e, out, depth + 1);
    }
  } else if (node is Map<String, dynamic>) {
    if (node['itemListElement'] != null) {
      _collectSteps(node['itemListElement'], out, depth + 1);
    } else if (node['item'] != null) {
      _collectSteps(node['item'], out, depth + 1);
    } else if (_hasType(node['@type'], 'HowToStep')) {
      final text = _str(node['text']) ?? _str(node['name']);
      if (text != null) _addStep(text, out);
    }
  }
}

void _addStep(String raw, List<String> out) {
  if (out.length >= maxSteps) return;
  final text = _oneLine(raw).replaceFirst(_stepMarker, '').trim();
  if (text.isEmpty) return;
  out.add(_cutTo(text, maxStepLength));
}

// ---- servings and time ----

int? _validServings(int? n) => n != null && n >= 1 && n <= 20 ? n : null;

int? _servings(Object? v) {
  if (v is num) {
    if (!v.isFinite || v.abs() > 1000) return null;
    return _validServings(v.toInt());
  }
  if (v is String) {
    final m = RegExp(r'\d+').firstMatch(v);
    return _validServings(m == null ? null : int.tryParse(m.group(0)!));
  }
  if (v is List<dynamic>) {
    for (final e in v) {
      final n = (e is num || e is String) ? _servings(e) : null;
      if (n != null) return n;
    }
  }
  return null;
}

final _isoDuration = RegExp(
  r'^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+)S)?)?$',
  caseSensitive: false,
);

/// Minutes of an ISO 8601 duration ("PT1H30M" is 90); seconds are ignored. Null when it is not a duration.
int? _duration(Object? v) {
  final s = _str(v);
  if (s == null) return null;
  final m = _isoDuration.firstMatch(s.trim());
  if (m == null || [1, 2, 3, 4].every((i) => m.group(i) == null)) return null;
  final days = _part(m.group(1));
  final hours = _part(m.group(2));
  final minutes = _part(m.group(3));
  if (days == null || hours == null || minutes == null) return null;
  return days * 1440 + hours * 60 + minutes;
}

/// One number of a duration. An absurdly long one becomes a huge value, so it is out of range and no overflow happens.
int? _part(String? s) {
  if (s == null) return 0;
  if (s.length > 12) return 1 << 40;
  return int.parse(s);
}

int? _sum(int? a, int? b) => a == null && b == null ? null : (a ?? 0) + (b ?? 0);

int? _minutes(Map<String, dynamic> node) {
  final total = _duration(node['totalTime']);
  final value = total ?? _sum(_duration(node['prepTime']), _duration(node['cookTime']));
  return value != null && value >= 1 && value <= 600 ? value : null;
}
