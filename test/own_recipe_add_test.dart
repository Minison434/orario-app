import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_r1.dart';
import 'package:my_app/core/l10n/s_s7.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_fetcher.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_providers.dart';
import 'package:my_app/features/own_recipes/presentation/add_recipe_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Preview rows whose key starts with [prefix].
Finder _rows(String prefix) => find.byWidgetPredicate((w) {
      final key = w.key;
      return key is ValueKey<String> && key.value.startsWith(prefix);
    });

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

class _Offline implements RecipePageFetcher {
  int calls = 0;

  @override
  Future<FetchedPage> fetch(Uri url) async {
    calls++;
    throw const NoNetworkException();
  }
}

const _url = 'https://example.com/mlyntsi';

const _text = '''
Млинці на молоці

Інгредієнти:
- 300 г борошна
- 500 мл молока
- 100 г топінамбура
- сіль за смаком

Приготування:
1. Змішайте борошно з молоком.
2. Смажте по 2 хвилини з кожного боку.
''';

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('from a link and a text to one saved recipe, on a narrow screen with large text', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(320, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    final fetcher = _Offline();
    final router = GoRouter(
      initialLocation: '/add-recipe',
      routes: [
        GoRoute(
          path: '/add-recipe',
          builder: (context, state) => AddRecipeScreen(initialUrl: state.uri.queryParameters['url']),
        ),
        GoRoute(path: '/recipes', builder: (context, state) => const Scaffold(body: Text('list'))),
        GoRoute(path: '/recipes/:id', builder: (context, state) => const Scaffold(body: Text('recipe page'))),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        recipePageFetcherProvider.overrideWithValue(fetcher),
      ],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await _settle(tester);

    // The choice of the way.
    expect(find.text(SR1.addRecipe), findsOneWidget);
    expect(find.byKey(const ValueKey('choose_link')), findsOneWidget);
    expect(find.byKey(const ValueKey('choose_text')), findsOneWidget);
    expect(find.byKey(const ValueKey('choose_manual')), findsOneWidget);

    // A link from outside only fills the field.
    router.go(Uri(path: '/recipes').toString());
    await _settle(tester);
    router.go(Uri(path: '/add-recipe', queryParameters: {'url': _url}).toString());
    await _settle(tester);
    expect(find.widgetWithText(TextField, _url), findsOneWidget);
    expect(fetcher.calls, 0);

    // A failed import keeps the typed link and offers the text way.
    await tester.tap(find.text(SS7.parse));
    await _settle(tester);
    expect(fetcher.calls, 1);
    expect(find.text(const NoNetworkException().message), findsOneWidget);
    expect(find.widgetWithText(TextField, _url), findsOneWidget);
    await tester.tap(find.text(SS7.pasteTextInstead));
    await _settle(tester);

    await tester.enterText(find.byKey(const ValueKey('recipe_text_field')), _text);
    await tester.pump();
    await tester.tap(find.text(SS7.parse));
    await _settle(tester);
    expect(find.text(SS7.previewTitle), findsOneWidget);
    expect(find.text(SS7.fromText), findsOneWidget);
    expect(find.text('топінамбура'), findsOneWidget);
    expect(find.text('сіль за смаком'), findsOneWidget);
    expect(_rows('preview_unpriced_'), findsOneWidget);
    expect(_rows('preview_priced_'), findsNWidgets(2));
    expect(find.text(SS7.unpricedNote), findsOneWidget);
    expect(find.text('${SS7.servings(4)} · ${SS7.notStated(SS7.minutes(30))}'), findsOneWidget);

    // A product for the unknown line.
    await tester.tap(find.text(SS7.pickProduct));
    await _settle(tester);
    expect(find.text(SS7.pickFor('топінамбура')), findsOneWidget);
    expect(find.byKey(const ValueKey('keep_no_price')), findsOneWidget);
    await tester.enterText(find.byType(TextField).last, 'Цукор');
    await _settle(tester);
    await tester.tap(find.widgetWithText(ListTile, 'Цукор').last);
    await _settle(tester);
    expect(find.text('топінамбура'), findsNothing);
    expect(_rows('preview_priced_'), findsNWidgets(3));
    expect(_rows('preview_unpriced_'), findsNothing);
    expect(find.text(SS7.unpricedNote), findsNothing);
    expect(find.text(SS7.pickProduct), findsNothing);

    // Two taps save once.
    await tester.tap(find.byKey(const ValueKey('preview_save')));
    await tester.tap(find.byKey(const ValueKey('preview_save')), warnIfMissed: false);
    await _settle(tester);
    expect(find.text('recipe page'), findsOneWidget);
    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('own_recipes_v1')!) as List<dynamic>;
    expect(saved, hasLength(1));
    final recipe = saved.single as Map<String, dynamic>;
    expect(recipe['title'], 'Млинці на молоці');
    expect((recipe['source'] as Map<String, dynamic>)['kind'], 'text');
    expect(recipe['lines'], hasLength(3));

    // The same text again is recognised as saved; leaving an unsaved draft asks first.
    router.go('/add-recipe');
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('choose_text')));
    await _settle(tester);
    await tester.enterText(find.byKey(const ValueKey('recipe_text_field')), _text);
    await tester.pump();
    await tester.tap(find.text(SS7.parse));
    await _settle(tester);
    expect(find.text(SS7.alreadySaved), findsOneWidget);
    expect(find.text(SS7.openRecipe), findsOneWidget);
    expect(find.byKey(const ValueKey('preview_save')), findsNothing);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.widgetWithText(TextField, _text), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byKey(const ValueKey('choose_text')), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text(SS7.leaveAsk), findsOneWidget);
    await tester.tap(find.text(SS7.stay));
    await _settle(tester);
    expect(find.byKey(const ValueKey('choose_text')), findsOneWidget);

    // A social link goes straight to the form, without the network.
    tester.platformDispatcher.textScaleFactorTestValue = 1;
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    await tester.tap(find.byKey(const ValueKey('choose_link')));
    await _settle(tester);
    await tester.enterText(find.byKey(const ValueKey('link_field')), 'https://www.instagram.com/reel/abc/');
    await tester.pump();
    await tester.tap(find.text(SS7.parse));
    await _settle(tester);
    expect(find.text(S.ownNewTitle), findsOneWidget);
    expect(find.text(SS7.videoKept), findsOneWidget);
    expect(find.text('https://www.instagram.com/reel/abc/'), findsOneWidget);
    expect(fetcher.calls, 1);
  });
}
