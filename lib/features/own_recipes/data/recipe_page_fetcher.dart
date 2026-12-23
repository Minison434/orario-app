import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

/// Why a recipe page could not be imported. [message] is shown to the person in Ukrainian.
sealed class RecipeImportException implements Exception {
  const RecipeImportException();

  String get message;

  @override
  String toString() => message;
}

/// The text has no usable link, or the link is not an https page on a public host.
class BadLinkException extends RecipeImportException {
  const BadLinkException();

  @override
  String get message => 'Це посилання не підходить. Потрібна адреса сторінки, що починається з https://';
}

/// The network failed, the host was not found, or the request timed out.
class NoNetworkException extends RecipeImportException {
  const NoNetworkException();

  @override
  String get message => 'Не вдалося завантажити сторінку. Перевірте інтернет і спробуйте ще раз.';
}

/// The site answered with an error, too many redirects, or a broken redirect.
class SiteRefusedException extends RecipeImportException {
  const SiteRefusedException([this.statusCode]);

  final int? statusCode;

  @override
  String get message => 'Сайт не віддав сторінку. Скопіюйте текст рецепта і вставте його вручну.';
}

/// The link leads to something that is not an HTML page.
class NotAPageException extends RecipeImportException {
  const NotAPageException();

  @override
  String get message => 'За цим посиланням не веб-сторінка.';
}

/// The page is bigger than the limit.
class PageTooLargeException extends RecipeImportException {
  const PageTooLargeException();

  @override
  String get message => 'Сторінка завелика, щоб її прочитати.';
}

/// The page has no schema.org recipe.
class NoRecipeException extends RecipeImportException {
  const NoRecipeException();

  @override
  String get message => 'На сторінці не знайдено рецепта. Скопіюйте текст рецепта і вставте його вручну.';
}

/// A downloaded page: [url] is the address after redirects.
class FetchedPage {
  const FetchedPage({required this.url, required this.html});

  final Uri url;
  final String html;
}

abstract class RecipePageFetcher {
  Future<FetchedPage> fetch(Uri url);
}

/// One HTTP exchange without following redirects. Replaced in tests.
class PageResponse {
  PageResponse({
    required this.statusCode,
    this.location,
    this.contentType,
    this.contentLength = -1,
    required this.body,
  });

  final int statusCode;

  /// Raw Location header value.
  final String? location;

  /// Raw Content-Type header value.
  final String? contentType;

  /// Content-Length header, -1 when unknown.
  final int contentLength;

  final Stream<List<int>> body;
}

abstract class PageTransport {
  Future<PageResponse> get(Uri url, InternetAddress address);

  void close();
}

typedef HostLookup = Future<List<InternetAddress>> Function(String host);

const _redirectStatuses = {301, 302, 303, 307, 308};
const _maxRedirects = 5;

class HttpRecipePageFetcher implements RecipePageFetcher {
  HttpRecipePageFetcher({
    PageTransport Function()? transport,
    HostLookup? lookup,
    this.timeout = const Duration(seconds: 15),
    this.maxBytes = 3 * 1024 * 1024,
  })  : _transport = transport ?? (() => _HttpPageTransport()),
        _lookup = lookup ?? _defaultLookup;

  final PageTransport Function() _transport;
  final HostLookup _lookup;

  /// Limit for the whole operation: all redirects and the body.
  final Duration timeout;

  final int maxBytes;

  static Future<List<InternetAddress>> _defaultLookup(String host) => InternetAddress.lookup(host);

  @override
  Future<FetchedPage> fetch(Uri url) async {
    final transport = _transport();
    try {
      return await _run(url, transport).timeout(timeout);
    } on TimeoutException {
      throw const NoNetworkException();
    } finally {
      transport.close();
    }
  }

  Future<FetchedPage> _run(Uri start, PageTransport transport) async {
    try {
      return await _follow(start, transport);
    } on RecipeImportException {
      rethrow;
    } on SocketException {
      throw const NoNetworkException();
    } on TlsException {
      throw const NoNetworkException();
    } on HttpException {
      throw const NoNetworkException();
    } on TimeoutException {
      throw const NoNetworkException();
    }
  }

  Future<FetchedPage> _follow(Uri start, PageTransport transport) async {
    var current = start;
    var redirects = 0;
    while (true) {
      final addresses = await _checkedAddress(current);
      final response = await _getFromAddresses(transport, current, addresses);
      final status = response.statusCode;

      if (_redirectStatuses.contains(status)) {
        final location = response.location;
        if (location == null) throw SiteRefusedException(status);
        await _discard(response.body);
        if (redirects >= _maxRedirects) throw SiteRefusedException(status);
        redirects++;
        current = _resolve(current, location, status);
        continue;
      }

      if (status != 200) throw SiteRefusedException(status);

      final type = response.contentType;
      if (type == null || type.split(';').first.trim().toLowerCase() != 'text/html') {
        throw const NotAPageException();
      }
      if (response.contentLength > maxBytes) throw const PageTooLargeException();

      final builder = BytesBuilder(copy: false);
      var total = 0;
      await for (final chunk in response.body) {
        total += chunk.length;
        if (total > maxBytes) throw const PageTooLargeException();
        builder.add(chunk);
      }
      return FetchedPage(url: current, html: _decode(builder.takeBytes(), type));
    }
  }

  /// Tries the checked addresses in order: a socket error moves on to the next one, the last error is
  /// rethrown. Any other error is not retried.
  Future<PageResponse> _getFromAddresses(PageTransport transport, Uri url, List<InternetAddress> addresses) async {
    for (var i = 0; i < addresses.length - 1; i++) {
      try {
        return await transport.get(url, addresses[i]);
      } on SocketException {
        continue;
      }
    }
    return transport.get(url, addresses.last);
  }

  /// Checks every address before a request. Returns all resolved addresses, in the order to try them.
  Future<List<InternetAddress>> _checkedAddress(Uri url) async {
    if (url.scheme != 'https' || url.host.isEmpty || url.userInfo.isNotEmpty) {
      throw const BadLinkException();
    }
    final host = url.host.toLowerCase().replaceFirst(RegExp(r'\.$'), '');
    if (host.isEmpty ||
        host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local')) {
      throw const BadLinkException();
    }
    final literal = InternetAddress.tryParse(host);
    final addresses = literal != null ? [literal] : await _lookup(host);
    if (addresses.isEmpty) throw const NoNetworkException();
    for (final address in addresses) {
      if (!isPublicAddress(address)) throw const BadLinkException();
    }
    return addresses;
  }

  Uri _resolve(Uri base, String location, int status) {
    try {
      return base.resolve(location);
    } on FormatException {
      throw SiteRefusedException(status);
    }
  }

  /// Cancels a redirect body without reading it.
  Future<void> _discard(Stream<List<int>> body) async {
    final subscription = body.listen((_) {});
    await subscription.cancel();
  }

  String _decode(Uint8List bytes, String? contentType) {
    final hasBom = bytes.length >= 3 && bytes[0] == 0xEF && bytes[1] == 0xBB && bytes[2] == 0xBF;
    var charset = _charsetFromHeader(contentType);
    charset ??= hasBom ? 'utf-8' : _charsetFromMeta(bytes);
    final data = hasBom ? bytes.sublist(3) : bytes;
    switch ((charset ?? 'utf-8').toLowerCase()) {
      case 'windows-1251':
      case 'cp1251':
        return _decodeCp1251(data);
      case 'iso-8859-1':
      case 'windows-1252':
      case 'latin1':
        return latin1.decode(data);
      default:
        return utf8.decode(data, allowMalformed: true);
    }
  }
}

final _headerCharset = RegExp(r'''charset\s*=\s*["']?([^";\s]+)''', caseSensitive: false);
final _metaTag = RegExp(r'<meta\b[^>]*>', caseSensitive: false);
final _metaCharset = RegExp(r'''charset\s*=\s*["']?\s*([a-z0-9_:.+-]+)''', caseSensitive: false);

String? _charsetFromHeader(String? contentType) {
  if (contentType == null) return null;
  return _headerCharset.firstMatch(contentType)?.group(1);
}

/// Looks for charset in the meta tags of the first 4096 bytes (both <meta charset> and http-equiv forms).
String? _charsetFromMeta(Uint8List bytes) {
  final head = latin1.decode(bytes.length > 4096 ? bytes.sublist(0, 4096) : bytes);
  for (final tag in _metaTag.allMatches(head)) {
    final m = _metaCharset.firstMatch(tag.group(0)!);
    if (m != null) return m.group(1);
  }
  return null;
}

/// Windows-1251 code points for bytes 0x80-0xBF (the Unicode standard table).
const _cp1251High = <int>[
  0x0402, 0x0403, 0x201A, 0x0453, 0x201E, 0x2026, 0x2020, 0x2021, //
  0x20AC, 0x2030, 0x0409, 0x2039, 0x040A, 0x040C, 0x040B, 0x040F,
  0x0452, 0x2018, 0x2019, 0x201C, 0x201D, 0x2022, 0x2013, 0x2014,
  0xFFFD, 0x2122, 0x0459, 0x203A, 0x045A, 0x045C, 0x045B, 0x045F,
  0x00A0, 0x040E, 0x045E, 0x0408, 0x00A4, 0x0490, 0x00A6, 0x00A7,
  0x0401, 0x00A9, 0x0404, 0x00AB, 0x00AC, 0x00AD, 0x00AE, 0x0407,
  0x00B0, 0x00B1, 0x0406, 0x0456, 0x0491, 0x00B5, 0x00B6, 0x00B7,
  0x0451, 0x2116, 0x0454, 0x00BB, 0x0458, 0x0405, 0x0455, 0x0457,
];

String _decodeCp1251(Uint8List data) {
  final out = StringBuffer();
  for (final b in data) {
    if (b < 0x80) {
      out.writeCharCode(b);
    } else if (b < 0xC0) {
      out.writeCharCode(_cp1251High[b - 0x80]);
    } else {
      out.writeCharCode(0x0410 + (b - 0xC0));
    }
  }
  return out.toString();
}

/// Whether the address is a public one that a recipe page may be loaded from.
bool isPublicAddress(InternetAddress address) {
  final raw = address.rawAddress;
  if (address.type == InternetAddressType.IPv4) return _publicIPv4(raw);
  if (raw.length != 16) return false;
  if (_hasPrefix(raw, const [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0xff, 0xff])) {
    return _publicIPv4(raw.sublist(12));
  }
  if (_hasPrefix(raw, const [0, 0x64, 0xff, 0x9b, 0, 0, 0, 0, 0, 0, 0, 0])) {
    return _publicIPv4(raw.sublist(12));
  }
  if ((raw[0] & 0xe0) != 0x20) return false; // only 2000::/3 is global unicast
  if (raw[0] == 0x20 && raw[1] == 0x01 && raw[2] == 0 && raw[3] == 0) return false; // 2001::/32 Teredo
  if (raw[0] == 0x20 && raw[1] == 0x01 && raw[2] == 0x0d && raw[3] == 0xb8) return false; // 2001:db8::/32
  if (raw[0] == 0x20 && raw[1] == 0x02) return false; // 2002::/16 6to4
  return true;
}

bool _hasPrefix(List<int> bytes, List<int> prefix) {
  for (var i = 0; i < prefix.length; i++) {
    if (bytes[i] != prefix[i]) return false;
  }
  return true;
}

bool _publicIPv4(List<int> b) {
  final first = b[0];
  final second = b[1];
  final third = b[2];
  if (first == 0 || first == 10 || first == 127) return false;
  if (first == 100 && second >= 64 && second <= 127) return false;
  if (first == 169 && second == 254) return false;
  if (first == 172 && second >= 16 && second <= 31) return false;
  if (first == 192 && second == 0 && (third == 0 || third == 2)) return false;
  if (first == 192 && second == 168) return false;
  if (first == 198 && (second == 18 || second == 19)) return false;
  if (first == 198 && second == 51 && third == 100) return false;
  if (first == 203 && second == 0 && third == 113) return false;
  return first < 224;
}

/// Real network transport. Connects to the checked address, TLS is checked against the host name.
class _HttpPageTransport implements PageTransport {
  final HttpClient _client = HttpClient()
    ..userAgent = 'Mozilla/5.0 (compatible; Orario/1.0; recipe import)'
    ..connectionTimeout = const Duration(seconds: 5)
    ..findProxy = (_) => 'DIRECT';

  @override
  Future<PageResponse> get(Uri url, InternetAddress address) async {
    // connect to the checked address (no second DNS lookup), TLS is verified against the host name
    _client.connectionFactory = (uri, proxyHost, proxyPort) async {
      final task = await Socket.startConnect(address, uri.port);
      return ConnectionTask.fromSocket(
        task.socket.then((s) => SecureSocket.secure(s, host: uri.host)),
        task.cancel,
      );
    };
    final request = await _client.getUrl(url);
    request.followRedirects = false;
    request.headers.set(HttpHeaders.acceptHeader, 'text/html');
    final response = await request.close();
    return PageResponse(
      statusCode: response.statusCode,
      location: response.headers.value(HttpHeaders.locationHeader),
      contentType: response.headers.value(HttpHeaders.contentTypeHeader),
      contentLength: response.contentLength,
      body: response,
    );
  }

  @override
  void close() => _client.close(force: true);
}
