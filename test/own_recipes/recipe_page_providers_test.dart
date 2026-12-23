import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_fetcher.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_providers.dart';

/// Stub fetcher: answers with [handler] and remembers every requested URL.
class StubFetcher implements RecipePageFetcher {
  StubFetcher(this.handler);

  final Future<FetchedPage> Function(Uri url) handler;
  final List<Uri> requested = [];

  @override
  Future<FetchedPage> fetch(Uri url) {
    requested.add(url);
    return handler(url);
  }
}

const _borschtHtml = '''
<html><head>
<script type="application/ld+json">
{"@context": "https://schema.org", "@type": "Recipe", "name": "Борщ",
 "recipeIngredient": ["2 яйця"], "recipeInstructions": ["Звари борщ"]}
</script>
</head><body></body></html>
''';

ProviderContainer _container(RecipePageFetcher fetcher) {
  final container = ProviderContainer(
    overrides: [recipePageFetcherProvider.overrideWithValue(fetcher)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  group('recipeImporterProvider', () {
    test('imports a recipe from the page of the link in the text', () async {
      final fetcher = StubFetcher((url) async => FetchedPage(url: url, html: _borschtHtml));
      final importer = _container(fetcher).read(recipeImporterProvider);

      final result = await importer.import('Глянь: https://example.com/borscht.', const {});

      expect(fetcher.requested, [Uri.parse('https://example.com/borscht')]);
      expect(result.source, Uri.parse('https://example.com/borscht'));
      expect(result.recipe.title, 'Борщ');
    });

    test('throws NoRecipeException when the page has no recipe', () async {
      final fetcher = StubFetcher(
        (url) async => FetchedPage(url: url, html: '<html><p>Привіт</p></html>'),
      );
      final importer = _container(fetcher).read(recipeImporterProvider);

      await expectLater(
        importer.import('https://example.com/no-recipe', const {}),
        throwsA(isA<NoRecipeException>()),
      );
    });

    test('throws BadLinkException without a link and does not fetch', () async {
      final fetcher = StubFetcher((url) async => FetchedPage(url: url, html: _borschtHtml));
      final importer = _container(fetcher).read(recipeImporterProvider);

      await expectLater(
        importer.import('просто текст без посилання', const {}),
        throwsA(isA<BadLinkException>()),
      );
      expect(fetcher.requested, isEmpty);
    });

    test('throws BadLinkException for an http link and does not fetch', () async {
      final fetcher = StubFetcher((url) async => FetchedPage(url: url, html: _borschtHtml));
      final importer = _container(fetcher).read(recipeImporterProvider);

      await expectLater(
        importer.import('http://example.com/borscht', const {}),
        throwsA(isA<BadLinkException>()),
      );
      expect(fetcher.requested, isEmpty);
    });

    test('propagates an error from the fetcher', () async {
      final fetcher = StubFetcher((url) async => throw const NoNetworkException());
      final importer = _container(fetcher).read(recipeImporterProvider);

      await expectLater(
        importer.import('https://example.com/borscht', const {}),
        throwsA(isA<NoNetworkException>()),
      );
    });
  });
}
