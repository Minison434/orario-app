// Helpers for route parameters. Route parameters are untrusted input:
// every function here returns null for bad values and never throws.

/// Reads a query parameter. A bad percent-encoding makes Uri throw; that gives null.
String? routeQuery(Uri uri, String name) {
  try {
    return uri.queryParameters[name];
  } catch (_) {
    return null;
  }
}

/// True if [s] has a control character (C0, DEL or C1).
bool _hasControl(String s) => RegExp(r'[\x00-\x1F\x7F-\x9F]').hasMatch(s);

/// Id from a path or query: 1..100 chars, no control characters, no '/'.
String? cleanRouteId(String? raw) {
  if (raw == null || raw.isEmpty || raw.length > 100) return null;
  if (raw.contains('/') || _hasControl(raw)) return null;
  return raw;
}

/// Https link: up to 2048 chars, no whitespace or control characters,
/// a host, and no user info.
String? cleanRouteUrl(String? raw) {
  if (raw == null || raw.isEmpty || raw.length > 2048) return null;
  if (RegExp(r'[\s\x00-\x1F\x7F-\x9F]').hasMatch(raw)) return null;
  final uri = Uri.tryParse(raw);
  if (uri == null) return null;
  if (uri.scheme != 'https') return null;
  if (uri.host.isEmpty) return null;
  if (uri.userInfo.isNotEmpty) return null;
  return raw;
}

/// Free text: drops control characters except \n and \t, trims, and keeps
/// at most 5000 code points (whole runes, so surrogate pairs are not split).
String? cleanRouteText(String? raw) {
  if (raw == null) return null;
  final buf = StringBuffer();
  for (final r in raw.runes) {
    final keep = r == 0x0A || r == 0x09 || (r >= 0x20 && !(r >= 0x7F && r <= 0x9F));
    if (keep) buf.writeCharCode(r);
  }
  final text = buf.toString().trim();
  if (text.isEmpty) return null;
  final runes = text.runes;
  if (runes.length <= 5000) return text;
  return String.fromCharCodes(runes.take(5000));
}

/// Portions: an int from 1 to 99, otherwise null.
int? cleanPortions(String? raw) {
  final n = int.tryParse(raw ?? '');
  if (n == null || n < 1 || n > 99) return null;
  return n;
}
