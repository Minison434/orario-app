import 'dart:convert';

/// Most things a person can add by hand.
const maxExtraItems = 100;

/// Longest name of a hand-added item.
const maxExtraTitle = 60;

/// Something the person wants to buy that is not in any recipe (bread, soap).
class ExtraItem {
  const ExtraItem({required this.id, required this.title, this.checked = false});

  final String id;
  final String title;
  final bool checked;

  ExtraItem copyWith({bool? checked}) => ExtraItem(id: id, title: title, checked: checked ?? this.checked);

  Map<String, Object> toJson() => {'id': id, 'title': title, 'checked': checked};
}

/// A clean name for an item, or null when the text cannot be one: spaces are
/// trimmed and collapsed, control characters are dropped, the length is 1..[maxExtraTitle].
String? cleanExtraTitle(String raw) {
  final text = raw.replaceAll(RegExp(r'[\u0000-\u001F\u007F]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.isEmpty || text.length > maxExtraTitle) return null;
  return text;
}

String encodeExtras(List<ExtraItem> items) => jsonEncode([for (final i in items) i.toJson()]);

/// True only when every stored item can be read back (nothing would be lost).
bool isExtrasIntact(String raw) {
  try {
    final list = jsonDecode(raw);
    return list is List && parseExtras(raw).length == list.length;
  } catch (_) {
    return false;
  }
}

/// Reads the saved list; anything unreadable is skipped, so a damaged file never blocks the app.
List<ExtraItem> parseExtras(String? source) {
  if (source == null) return const [];
  try {
    final raw = jsonDecode(source);
    if (raw is! List) return const [];
    final seen = <String>{};
    final result = <ExtraItem>[];
    for (final entry in raw) {
      if (entry is! Map) continue;
      final id = entry['id'];
      final title = entry['title'] is String ? cleanExtraTitle(entry['title'] as String) : null;
      if (id is! String || id.isEmpty || title == null || !seen.add(id)) continue;
      result.add(ExtraItem(id: id, title: title, checked: entry['checked'] == true));
      if (result.length == maxExtraItems) break;
    }
    return result;
  } on FormatException {
    return const [];
  }
}
