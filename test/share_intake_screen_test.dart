import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s7.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/legal/data/consent.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_fetcher.dart';
import 'package:my_app/features/own_recipes/data/recipe_page_providers.dart';
import 'package:my_app/features/own_recipes/data/share_intake.dart';
import 'package:my_app/features/own_recipes/presentation/add_recipe_screen.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

class _FakeShare implements ShareSource {
  String? text;
  final controller = StreamController<String>.broadcast();

  @override
  Future<String?> initialText() async => text;

  @override
  Stream<String> get texts => controller.stream;
}

class _NoFetch implements RecipePageFetcher {
  int calls = 0;

  @override
  Future<FetchedPage> fetch(Uri url) async {
    calls++;
    throw const NoNetworkException();
  }
}

const _recipeText = 'Млинці\nІнгредієнти:\n300 г борошна\nПриготування:\nСмажте.';

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('shared links and texts open adding a recipe, after consent when it is needed', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final fetcher = _NoFetch();

    Future<_FakeShare> start(String? initial, {bool consent = false}) async {
      final source = _FakeShare()..text = initial;
      addTearDown(source.controller.close);
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [
          appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
          todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
          shareSourceProvider.overrideWithValue(source),
          recipePageFetcherProvider.overrideWithValue(fetcher),
          consentRequiredProvider.overrideWithValue(consent),
        ],
        child: const OrarioApp(),
      ));
      await _settle(tester);
      return source;
    }

    // A TikTok link: the form with the link.
    await start('Дивись https://vm.tiktok.com/ZMabc123/ класна страва');
    expect(find.text(S.ownNewTitle), findsOneWidget);
    expect(find.text('https://vm.tiktok.com/ZMabc123/'), findsOneWidget);

    // A plain link while the app is open: the field is filled, nothing is fetched.
    var source = await start(null);
    expect(find.byType(AddRecipeScreen), findsNothing);
    source.controller.add('https://example.com/mlyntsi');
    await _settle(tester);
    expect(find.widgetWithText(TextField, 'https://example.com/mlyntsi'), findsOneWidget);
    expect(find.byKey(const ValueKey('link_field')), findsOneWidget);
    expect(fetcher.calls, 0);
    // The same thing again does not open a second screen.
    source.controller.add('https://example.com/mlyntsi');
    await _settle(tester);
    expect(find.byType(AddRecipeScreen, skipOffstage: false), findsOneWidget);

    // A text: the text way, filled.
    await start(_recipeText);
    expect(find.byKey(const ValueKey('recipe_text_field')), findsOneWidget);
    expect(find.widgetWithText(TextField, _recipeText), findsOneWidget);

    // Before consent nothing opens; after accepting the latest one opens once.
    source = await start('https://example.com/old', consent: true);
    source.controller.add('https://example.com/new');
    await _settle(tester);
    expect(find.text(S.consentAccept), findsOneWidget);
    expect(find.byType(AddRecipeScreen, skipOffstage: false), findsNothing);
    await tester.tap(find.text(S.consentAccept));
    await _settle(tester);
    await _settle(tester);
    expect(find.byType(AddRecipeScreen, skipOffstage: false), findsOneWidget);
    expect(find.widgetWithText(TextField, 'https://example.com/new'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.byType(AddRecipeScreen, skipOffstage: false), findsNothing);
    expect(find.text(SS7.linkLabel), findsNothing);
  });

  test('a long caption around a link is kept as text', () {
    expect(shareTarget('  '), isNull);
    expect(shareTarget('https://example.com/a'), '/add-recipe?url=https%3A%2F%2Fexample.com%2Fa');
    expect(Uri.parse(shareTarget('http://example.com/a')!).queryParameters.keys, ['text']);
    expect(Uri.parse(shareTarget('https://example.com/a\n1\n2\n3')!).queryParameters.keys, ['text']);
    expect(Uri.parse(shareTarget('https://example.com/a ${'слово ' * 40}')!).queryParameters.keys, ['text']);
  });
}
