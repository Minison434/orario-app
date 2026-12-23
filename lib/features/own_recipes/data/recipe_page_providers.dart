import 'dart:isolate';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/recipe_page.dart';
import '../domain/shared_link.dart';
import 'recipe_page_fetcher.dart';

final recipePageFetcherProvider = Provider<RecipePageFetcher>((ref) => HttpRecipePageFetcher());

/// Turns a shared link (or a text with a link) into a recipe from the page.
class RecipeImporter {
  RecipeImporter(this._fetcher, {this.parseTimeout = const Duration(seconds: 10)});

  final RecipePageFetcher _fetcher;

  /// Longest time for parsing a big page in the background isolate.
  final Duration parseTimeout;

  /// [text] is a link or a text containing one. Throws RecipeImportException.
  Future<RecipePage> import(String text, Map<String, String> catalog) async {
    final link = extractWebUrl(text);
    if (link == null) throw const BadLinkException();
    final uri = Uri.tryParse(link);
    if (uri == null || uri.scheme != 'https') throw const BadLinkException();
    final page = await _fetcher.fetch(uri);
    final job = _parseJob(page.html, page.url, catalog);
    final RecipePage? recipe;
    if (page.html.length >= _isolateMinLength) {
      // A big page is parsed off the UI thread.
      recipe = await Isolate.run(job).timeout(
        parseTimeout,
        onTimeout: () => throw const PageTooLargeException(),
      );
    } else {
      recipe = job();
    }
    if (recipe == null) throw const NoRecipeException();
    return recipe;
  }
}

/// Pages from this size (in characters) up are parsed in an isolate.
const _isolateMinLength = 32 * 1024;

/// The parse job. It captures only its arguments, never the importer.
RecipePage? Function() _parseJob(String html, Uri url, Map<String, String> catalog) =>
    () => parseRecipePage(html, url, catalog);

final recipeImporterProvider = Provider<RecipeImporter>(
  (ref) => RecipeImporter(ref.watch(recipePageFetcherProvider)),
);
