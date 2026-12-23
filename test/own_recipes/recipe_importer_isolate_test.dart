import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_fetcher.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_providers.dart';

class _FixedFetcher implements RecipePageFetcher {
  _FixedFetcher(this.html);

  final String html;

  @override
  Future<FetchedPage> fetch(Uri url) async => FetchedPage(url: url, html: html);
}

/// A page with one schema.org recipe and [padding] characters of other markup.
String _page(int padding) {
  final json = jsonEncode({
    '@context': 'https://schema.org',
    '@type': 'Recipe',
    'name': 'Велика сторінка',
    'recipeIngredient': ['2 яйця'],
    'recipeInstructions': ['Змішайте яйця.'],
  });
  return '<!DOCTYPE html><html><head>'
      '<script type="application/ld+json">$json</script></head>'
      '<body><p>${'x' * padding}</p></body></html>';
}

void main() {
  final url = Uri.parse('https://example.com/velyka');

  test('a page over 32 KB is parsed in an isolate and imports fine', () async {
    final html = _page(40 * 1024);
    expect(html.length, greaterThanOrEqualTo(32 * 1024));
    final importer = RecipeImporter(_FixedFetcher(html));
    final page = await importer.import(url.toString(), const {});
    expect(page.recipe.lines.length, 1);
    expect(page.source, url);
  });

  test('a big page that parses longer than parseTimeout throws PageTooLargeException', () async {
    final importer = RecipeImporter(_FixedFetcher(_page(40 * 1024)), parseTimeout: Duration.zero);
    await expectLater(
      importer.import(url.toString(), const {}),
      throwsA(isA<PageTooLargeException>()),
    );
  });
}
