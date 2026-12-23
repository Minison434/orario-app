// Pictures of adding a recipe of one's own.
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s7.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_fetcher.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_providers.dart';

import 'shot_kit.dart';

class _NoRecipe implements RecipePageFetcher {
  @override
  Future<FetchedPage> fetch(Uri url) async => throw const NoRecipeException();
}

const _text = '''
Млинці на молоці

Інгредієнти:
- 300 г борошна
- 500 мл молока
- 2 яйця
- 100 г топінамбура
- сіль за смаком

Приготування:
1. Змішайте борошно з молоком і яйцями.
2. Смажте по 2 хвилини з кожного боку.
''';

final _textRoute = Uri(path: '/add-recipe', queryParameters: {'text': _text}).toString();

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settleShot(tester);
}

Future<void> _preview(WidgetTester tester, ProviderContainer _) => _tap(tester, find.text(SS7.parse));

Future<void> _filled(WidgetTester tester, ProviderContainer container) async {
  await _preview(tester, container);
  await _tap(tester, find.byKey(const ValueKey('preview_edit')));
}

void main() {
  screenShot('s7_choose', route: '/add-recipe');
  screenShot(
    's7_link_error',
    route: '/add-recipe',
    overrides: [recipePageFetcherProvider.overrideWithValue(_NoRecipe())],
    prepare: (tester, _) async {
      await _tap(tester, find.byKey(const ValueKey('choose_link')));
      await tester.enterText(find.byKey(const ValueKey('link_field')), 'https://example.com/mlyntsi');
      await tester.pump();
      await _tap(tester, find.text(SS7.parse));
    },
  );
  screenShot('s7_preview', route: _textRoute, prepare: _preview);
  screenShot('s7_form_empty', route: '/own-recipe/new');
  screenShot('s7_form_filled', route: _textRoute, prepare: _filled);
  screenShot('s7_picker', route: _textRoute, prepare: (tester, container) async {
    await _preview(tester, container);
    await _tap(tester, find.text(SS7.pickProduct));
  });
  screenShot('s7_more', route: _textRoute, prepare: (tester, container) async {
    await _filled(tester, container);
    Future<void> show() =>
        Scrollable.ensureVisible(tester.element(find.byKey(const ValueKey('form_more'))), alignment: 0.15);
    await show();
    await settleShot(tester);
    await _tap(tester, find.byKey(const ValueKey('form_more')));
    await show();
  });
  screenShot('s7_form_big_text', route: _textRoute, textScale: 1.3, prepare: _filled);
}
