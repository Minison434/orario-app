// Reads a schema.org Recipe from microdata (itemscope, itemtype and itemprop attributes).
// Used only when a page has no JSON-LD recipe. Never throws; no Recipe markup gives null.
// Nothing is guessed from class names or layout: only the attributes above count.

// Elements without a closing tag.
const _voidTags = {'meta', 'br', 'img', 'input', 'hr', 'link', 'source', 'wbr', 'area', 'base', 'col', 'embed', 'track'};

final _comment = RegExp(r'<!--.*?-->', dotAll: true);
final _scriptOrStyle = RegExp(r'<(script|style)\b[^>]*>.*?</\1\s*>', caseSensitive: false, dotAll: true);
final _tag = RegExp(r'''<(/?)([a-zA-Z][a-zA-Z0-9-]*)((?:[^>"']|"[^"]*"|'[^']*')*)>''');
final _attr = RegExp(r'''([a-zA-Z_:][-a-zA-Z0-9_:.]*)(?:\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s"'=<>`]+)))?''');
final _recipeType = RegExp(r'^https?://schema\.org/Recipe/?$', caseSensitive: false);
final _spaces = RegExp(r'\s+');

/// One element of the page: its tag, attributes, where its content starts and ends in the cleaned HTML,
/// and the nearest ancestor that is an item (itemscope).
class _Elem {
  _Elem(this.tag, this.attrs, this.openEnd, this.scope);

  final String tag;
  final Map<String, String> attrs;
  final int openEnd;
  final _Elem? scope;
  int closeStart = -1;

  bool get isItem => attrs.containsKey('itemscope');
}

Map<String, String> _attrsOf(String s) {
  final out = <String, String>{};
  for (final m in _attr.allMatches(s)) {
    out.putIfAbsent(m.group(1)!.toLowerCase(), () => m.group(2) ?? m.group(3) ?? m.group(4) ?? '');
  }
  return out;
}

_Elem? _nearestItem(List<_Elem> stack) {
  for (var i = stack.length - 1; i >= 0; i--) {
    if (stack[i].isItem) return stack[i];
  }
  return null;
}

/// Closes the open elements from [index] up to the top, at position [at].
void _closeFrom(List<_Elem> stack, int index, int at) {
  for (var i = stack.length - 1; i >= index; i--) {
    stack[i].closeStart = at;
  }
  stack.removeRange(index, stack.length);
}

/// All elements in order of their start tags. An end tag closes the nearest open element with that tag;
/// unmatched end tags are ignored. A new <li> or <p> closes an open one at the top.
List<_Elem> _elements(String html) {
  final all = <_Elem>[];
  final stack = <_Elem>[];
  for (final m in _tag.allMatches(html)) {
    final tag = m.group(2)!.toLowerCase();
    if (m.group(1)!.isNotEmpty) {
      final index = stack.lastIndexWhere((e) => e.tag == tag);
      if (index >= 0) _closeFrom(stack, index, m.start);
      continue;
    }
    if ((tag == 'li' || tag == 'p') && stack.isNotEmpty && stack.last.tag == tag) {
      _closeFrom(stack, stack.length - 1, m.start);
    }
    final rest = m.group(3)!;
    final elem = _Elem(tag, _attrsOf(rest), m.end, _nearestItem(stack));
    all.add(elem);
    if (_voidTags.contains(tag) || rest.trimRight().endsWith('/')) {
      elem.closeStart = m.end;
    } else {
      stack.add(elem);
    }
  }
  _closeFrom(stack, 0, html.length);
  return all;
}

/// The value of an itemprop element: attribute content, else datetime, else the inner HTML.
/// The inner HTML of an item (a HowToStep) is kept as it is; other inner HTML has its whitespace collapsed,
/// so that one ingredient stays one line.
String _valueOf(_Elem e, String html) {
  final content = e.attrs['content'];
  if (content != null) return content.trim();
  final datetime = e.attrs['datetime'];
  if (datetime != null) return datetime.trim();
  final inner = html.substring(e.openEnd, e.closeStart);
  return (e.isItem ? inner : inner.replaceAll(_spaces, ' ')).trim();
}

/// The recipe in microdata of [html]: name, recipeIngredient (a list of strings), recipeInstructions (one
/// string: all instruction values joined with '<br>', so that a list of steps is not flattened into one step),
/// recipeYield, totalTime, prepTime and cookTime (the last ones are strings or null). Only the properties of
/// the Recipe item itself count, so an author's name is ignored. Null when the page has no schema.org Recipe item.
Map<String, dynamic>? microdataRecipe(String html) {
  try {
    final clean = html.replaceAll(_comment, '').replaceAll(_scriptOrStyle, '');
    final all = _elements(clean);
    _Elem? recipe;
    for (final e in all) {
      if (e.isItem && _recipeType.hasMatch((e.attrs['itemtype'] ?? '').trim())) {
        recipe = e;
        break;
      }
    }
    if (recipe == null) return null;

    // Property name and value, in the order of the page.
    final props = <MapEntry<String, String>>[];
    for (final e in all) {
      final itemprop = e.attrs['itemprop'];
      if (itemprop == null || !identical(e.scope, recipe)) continue;
      final value = _valueOf(e, clean);
      if (value.isEmpty) continue;
      for (final name in itemprop.trim().split(_spaces)) {
        if (name.isNotEmpty) props.add(MapEntry(name, value));
      }
    }

    List<String> valuesOf(Set<String> names) => [
          for (final p in props)
            if (names.contains(p.key)) p.value,
        ];
    String? first(String name) {
      final values = valuesOf({name});
      return values.isEmpty ? null : values.first;
    }

    return {
      'name': first('name'),
      'recipeIngredient': valuesOf({'recipeIngredient', 'ingredients'}),
      'recipeInstructions': valuesOf({'recipeInstructions'}).join('<br>'),
      'recipeYield': first('recipeYield'),
      'totalTime': first('totalTime'),
      'prepTime': first('prepTime'),
      'cookTime': first('cookTime'),
    };
  } on Object {
    return null;
  }
}
