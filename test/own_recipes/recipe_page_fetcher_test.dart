import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_fetcher.dart';

/// Fake transport: answers by URL and remembers every requested URL.
class FakeTransport implements PageTransport {
  FakeTransport(this._handler);

  final Future<PageResponse> Function(Uri url) _handler;
  final List<Uri> requested = [];
  bool closed = false;

  @override
  Future<PageResponse> get(Uri url, InternetAddress address) {
    requested.add(url);
    return _handler(url);
  }

  @override
  void close() => closed = true;
}

FakeTransport routesOf(Map<String, PageResponse Function()> routes) => FakeTransport((url) async {
      final make = routes[url.toString()];
      if (make == null) throw StateError('no route for $url');
      return make();
    });

PageResponse Function() reply({
  int status = 200,
  String? location,
  String? type = 'text/html; charset=utf-8',
  int length = -1,
  List<int> bytes = const <int>[],
}) =>
    () => PageResponse(
          statusCode: status,
          location: location,
          contentType: type,
          contentLength: length,
          body: Stream.value(bytes),
        );

PageResponse Function() htmlReply(String html) => reply(bytes: utf8.encode(html));

Future<List<InternetAddress>> publicLookup(String host) async => [InternetAddress('93.184.216.34')];

HttpRecipePageFetcher fetcherFor(
  FakeTransport transport, {
  HostLookup? lookup,
  Duration timeout = const Duration(seconds: 5),
  int maxBytes = 3 * 1024 * 1024,
}) =>
    HttpRecipePageFetcher(
      transport: () => transport,
      lookup: lookup ?? publicLookup,
      timeout: timeout,
      maxBytes: maxBytes,
    );

final _start = Uri.parse('https://example.com/borscht');

void main() {
  group('HttpRecipePageFetcher', () {
    test('returns the html of an ok page', () async {
      final transport = routesOf({
        'https://example.com/borscht': htmlReply('<html>Борщ</html>'),
      });
      final page = await fetcherFor(transport).fetch(_start);
      expect(page.url, _start);
      expect(page.html, '<html>Борщ</html>');
      expect(transport.closed, isTrue);
    });

    test('refuses an http link without asking the network', () async {
      final transport = routesOf({});
      await expectLater(
        fetcherFor(transport).fetch(Uri.parse('http://example.com/borscht')),
        throwsA(isA<BadLinkException>()),
      );
      expect(transport.requested, isEmpty);
    });

    test('refuses a redirect to http', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(status: 302, location: 'http://example.com/b'),
      });
      await expectLater(
        fetcherFor(transport).fetch(_start),
        throwsA(isA<BadLinkException>()),
      );
      expect(transport.requested, [_start]);
    });

    test('refuses localhost names without asking the network', () async {
      for (final url in [
        'https://localhost/x',
        'https://a.localhost/x',
        'https://printer.local/x',
        'https://LOCALHOST./x',
      ]) {
        final transport = routesOf({});
        await expectLater(
          fetcherFor(transport).fetch(Uri.parse(url)),
          throwsA(isA<BadLinkException>()),
        );
        expect(transport.requested, isEmpty, reason: url);
      }
    });

    test('refuses literal private addresses', () async {
      for (final url in [
        'https://127.0.0.1/x',
        'https://10.0.0.1/x',
        'https://192.168.1.1/x',
        'https://[::1]/x',
      ]) {
        final transport = routesOf({});
        await expectLater(
          fetcherFor(transport).fetch(Uri.parse(url)),
          throwsA(isA<BadLinkException>()),
        );
        expect(transport.requested, isEmpty, reason: url);
      }
    });

    test('refuses a name that resolves to a private address', () async {
      final transport = routesOf({});
      await expectLater(
        fetcherFor(transport, lookup: (host) async => [InternetAddress('10.1.2.3')]).fetch(_start),
        throwsA(isA<BadLinkException>()),
      );
      expect(transport.requested, isEmpty);
    });

    test('refuses a redirect to a private host and never asks for it', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(status: 302, location: 'https://10.0.0.5/b'),
      });
      await expectLater(
        fetcherFor(transport).fetch(_start),
        throwsA(isA<BadLinkException>()),
      );
      expect(transport.requested, [_start]);
    });

    test('follows 5 redirects', () async {
      final routes = <String, PageResponse Function()>{};
      for (var i = 0; i < 5; i++) {
        routes['https://example.com/r$i'] = reply(status: 301, location: '/r${i + 1}');
      }
      routes['https://example.com/r5'] = htmlReply('<p>ok</p>');
      final page = await fetcherFor(routesOf(routes)).fetch(Uri.parse('https://example.com/r0'));
      expect(page.url, Uri.parse('https://example.com/r5'));
      expect(page.html, '<p>ok</p>');
    });

    test('fails on the 6th redirect', () async {
      final routes = <String, PageResponse Function()>{};
      for (var i = 0; i < 6; i++) {
        routes['https://example.com/r$i'] = reply(status: 302, location: '/r${i + 1}');
      }
      routes['https://example.com/r6'] = htmlReply('<p>ok</p>');
      await expectLater(
        fetcherFor(routesOf(routes)).fetch(Uri.parse('https://example.com/r0')),
        throwsA(isA<SiteRefusedException>()),
      );
    });

    test('resolves a relative redirect', () async {
      final transport = routesOf({
        'https://example.com/a/b': reply(status: 301, location: '../c?x=1'),
        'https://example.com/c?x=1': htmlReply('<p>ok</p>'),
      });
      final page = await fetcherFor(transport).fetch(Uri.parse('https://example.com/a/b'));
      expect(page.url, Uri.parse('https://example.com/c?x=1'));
    });

    test('refuses a redirect without location', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(status: 302),
      });
      await expectLater(
        fetcherFor(transport).fetch(_start),
        throwsA(isA<SiteRefusedException>()),
      );
    });

    test('refuses 403, 404 and 429 with the status code', () async {
      for (final status in [403, 404, 429]) {
        final transport = routesOf({
          'https://example.com/borscht': reply(status: status),
        });
        await expectLater(
          fetcherFor(transport).fetch(_start),
          throwsA(isA<SiteRefusedException>().having((e) => e.statusCode, 'statusCode', status)),
        );
      }
    });

    test('refuses a pdf and a page without content type', () async {
      for (final type in <String?>['application/pdf', null]) {
        final transport = routesOf({
          'https://example.com/borscht': reply(type: type, bytes: utf8.encode('%PDF')),
        });
        await expectLater(
          fetcherFor(transport).fetch(_start),
          throwsA(isA<NotAPageException>()),
        );
      }
    });

    test('refuses a page that is too large by content length', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(length: 1000, bytes: utf8.encode('x')),
      });
      await expectLater(
        fetcherFor(transport, maxBytes: 100).fetch(_start),
        throwsA(isA<PageTooLargeException>()),
      );
    });

    test('refuses a page that is too large by streamed bytes', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(bytes: List<int>.filled(200, 0x61)),
      });
      await expectLater(
        fetcherFor(transport, maxBytes: 100).fetch(_start),
        throwsA(isA<PageTooLargeException>()),
      );
    });

    test('maps socket and TLS errors to NoNetworkException', () async {
      final errors = <Object>[
        SocketException('boom'),
        HandshakeException('bad certificate'),
      ];
      for (final error in errors) {
        final transport = FakeTransport((url) async => throw error);
        await expectLater(
          fetcherFor(transport).fetch(_start),
          throwsA(isA<NoNetworkException>()),
        );
        expect(transport.closed, isTrue);
      }
    });

    test('times out when the transport never answers', () async {
      final transport = FakeTransport((url) => Completer<PageResponse>().future);
      await expectLater(
        fetcherFor(transport, timeout: const Duration(milliseconds: 50)).fetch(_start),
        throwsA(isA<NoNetworkException>()),
      );
      expect(transport.closed, isTrue);
    });

    test('times out when the body never ends', () async {
      final transport = FakeTransport((url) async => PageResponse(
            statusCode: 200,
            contentType: 'text/html',
            body: StreamController<List<int>>().stream,
          ));
      await expectLater(
        fetcherFor(transport, timeout: const Duration(milliseconds: 50)).fetch(_start),
        throwsA(isA<NoNetworkException>()),
      );
      expect(transport.closed, isTrue);
    });

    test('decodes utf-8 from the header', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(
          type: 'text/html; charset=utf-8',
          bytes: utf8.encode('Борщ і сіль'),
        ),
      });
      final page = await fetcherFor(transport).fetch(_start);
      expect(page.html, 'Борщ і сіль');
    });

    test('removes a utf-8 BOM', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(
          type: 'text/html',
          bytes: [0xEF, 0xBB, 0xBF, ...utf8.encode('Борщ і сіль')],
        ),
      });
      final page = await fetcherFor(transport).fetch(_start);
      expect(page.html, 'Борщ і сіль');
    });

    const borschtCp1251 = [0xC1, 0xEE, 0xF0, 0xF9, 0x20, 0xB3, 0x20, 0xF1, 0xB3, 0xEB, 0xFC];

    test('decodes windows-1251 from the header', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(
          type: 'text/html; charset=windows-1251',
          bytes: borschtCp1251,
        ),
      });
      final page = await fetcherFor(transport).fetch(_start);
      expect(page.html, 'Борщ і сіль');
    });

    test('decodes windows-1251 from <meta charset>', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(
          type: 'text/html',
          bytes: [...latin1.encode('<meta charset="windows-1251">'), ...borschtCp1251],
        ),
      });
      final page = await fetcherFor(transport).fetch(_start);
      expect(page.html, contains('Борщ і сіль'));
    });

    test('decodes windows-1251 from http-equiv meta', () async {
      final transport = routesOf({
        'https://example.com/borscht': reply(
          type: 'text/html',
          bytes: [
            ...latin1.encode(
              '<meta http-equiv="Content-Type" content="text/html; charset=windows-1251">',
            ),
            ...borschtCp1251,
          ],
        ),
      });
      final page = await fetcherFor(transport).fetch(_start);
      expect(page.html, contains('Борщ і сіль'));
    });

    test('isPublicAddress table', () {
      const publicV4 = ['8.8.8.8', '93.184.216.34', '100.128.0.1', '172.32.0.1', '192.169.0.1'];
      const privateV4 = [
        '0.0.0.1',
        '10.0.0.1',
        '100.64.0.1',
        '100.127.255.255',
        '127.0.0.1',
        '169.254.1.1',
        '172.16.0.1',
        '172.31.255.255',
        '192.0.0.1',
        '192.0.2.1',
        '192.168.1.1',
        '198.18.0.1',
        '198.19.255.255',
        '198.51.100.1',
        '203.0.113.5',
        '224.0.0.1',
        '255.255.255.255',
      ];
      const publicV6 = ['2606:4700::1111', '::ffff:8.8.8.8', '64:ff9b::8.8.8.8'];
      const privateV6 = [
        '::1',
        'fe80::1',
        'fc00::1',
        'ff02::1',
        '2001::1',
        '2001:db8::1',
        '2002::1',
        '::ffff:127.0.0.1',
        '64:ff9b::10.0.0.1',
      ];
      for (final s in publicV4 + publicV6) {
        expect(isPublicAddress(InternetAddress(s)), isTrue, reason: s);
      }
      for (final s in privateV4 + privateV6) {
        expect(isPublicAddress(InternetAddress(s)), isFalse, reason: s);
      }
    });

    test('every exception has a non-empty Ukrainian message', () {
      final all = <RecipeImportException>[
        const BadLinkException(),
        const NoNetworkException(),
        const SiteRefusedException(404),
        const NotAPageException(),
        const PageTooLargeException(),
        const NoRecipeException(),
      ];
      for (final e in all) {
        expect(e.message, isNotEmpty, reason: e.runtimeType.toString());
      }
    });
  });

  group('several addresses of a host', () {
    Future<List<InternetAddress>> twoAddresses(String host) async =>
        [InternetAddress('93.184.216.34'), InternetAddress('93.184.216.35')];

    HttpRecipePageFetcher withTransport(_AddressTransport transport) => HttpRecipePageFetcher(
          transport: () => transport,
          lookup: twoAddresses,
          timeout: const Duration(seconds: 5),
        );

    test('a socket error on the first address moves on to the next one', () async {
      final transport = _AddressTransport((address) async {
        if (address.address == '93.184.216.34') throw SocketException('unreachable');
        return htmlReply('<html><body>ok</body></html>')();
      });
      final page = await withTransport(transport).fetch(_start);
      expect(page.html, contains('ok'));
      expect(transport.tried, ['93.184.216.34', '93.184.216.35']);
    });

    test('a socket error on every address gives NoNetworkException after the last one', () async {
      final transport = _AddressTransport((address) async => throw SocketException('unreachable'));
      await expectLater(withTransport(transport).fetch(_start), throwsA(isA<NoNetworkException>()));
      expect(transport.tried, ['93.184.216.34', '93.184.216.35']);
    });

    test('a TLS error is not retried on the next address', () async {
      final transport = _AddressTransport((address) async => throw HandshakeException('bad certificate'));
      await expectLater(withTransport(transport).fetch(_start), throwsA(isA<NoNetworkException>()));
      expect(transport.tried, ['93.184.216.34']);
    });
  });
}

/// Fake transport that answers by address and remembers the addresses it was asked for.
class _AddressTransport implements PageTransport {
  _AddressTransport(this._answer);

  final Future<PageResponse> Function(InternetAddress address) _answer;
  final List<String> tried = [];

  @override
  Future<PageResponse> get(Uri url, InternetAddress address) {
    tried.add(address.address);
    return _answer(address);
  }

  @override
  void close() {}
}
