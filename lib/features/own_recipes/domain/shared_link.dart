/// Finds a TikTok video link in text shared from another app.
///
/// Only https links on tiktok.com (and its subdomains, e.g. vm.tiktok.com) are
/// accepted; everything else is ignored, so a share from an unknown source cannot
/// put an arbitrary address into a recipe.
String? extractTikTokUrl(String text) {
  for (final match in RegExp(r'https://[^\s<>"]+').allMatches(text)) {
    // Drop punctuation that usually follows a link in a sentence.
    final raw = match.group(0)!.replaceFirst(RegExp(r'[.,;:!?)\]]+$'), '');
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.scheme != 'https') continue;
    final host = uri.host.toLowerCase();
    if (host == 'tiktok.com' || host.endsWith('.tiktok.com')) return raw;
  }
  return null;
}

/// Finds the first http or https link with a host in [text], for importing a recipe page.
///
/// Punctuation glued to the end of the link is dropped. The link may be http;
/// the page fetcher rejects it later. Returns null when there is no such link.
String? extractWebUrl(String text) {
  for (final match in RegExp(r'https?://[^\s<>"]+').allMatches(text)) {
    final raw = match.group(0)!.replaceFirst(RegExp(r'[.,;:!?)\]]+$'), '');
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host.isEmpty) continue;
    return raw;
  }
  return null;
}

/// Whether [uri] is an https link to one video (a profile or a feed is not).
bool isVideoLink(Uri uri) {
  if (uri.scheme != 'https') return false;
  final host = uri.host.toLowerCase();
  final path = [for (final s in uri.pathSegments) if (s.isNotEmpty) s];
  bool on(String domain) => host == domain || host.endsWith('.$domain');
  if (on('instagram.com')) {
    return path.length > 1 && const {'reel', 'reels', 'p', 'tv'}.contains(path.first);
  }
  if (host == 'vm.tiktok.com' || host == 'vt.tiktok.com') return path.isNotEmpty;
  if (on('tiktok.com')) {
    final video = path.indexOf('video');
    return (video >= 0 && video < path.length - 1) || (path.length > 1 && path.first == 't');
  }
  if (host == 'youtu.be') return path.isNotEmpty;
  if (on('youtube.com')) return path.length > 1 && path.first == 'shorts';
  return false;
}
