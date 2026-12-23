import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s7.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/own_recipes/presentation/add_recipe_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

const _tiktok = 'https://www.tiktok.com/@kuhar/video/7300000000000000000';

const _caption = '''
Найсмачніші млинці на молоці!

Інгредієнти:
- 300 г борошна
- 500 мл молока
- сіль за смаком

Приготування:
1. Змішайте борошно з молоком.
2. Смажте по 2 хвилини з кожного боку.

Ще більше рецептів у моєму профілі, дивіться відео: $_tiktok
#їжа #рецепти #млинці
''';

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('shared TikTok caption: link shown in preview, kept on save, not a step', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(400, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      initialLocation: '/add-recipe',
      routes: [
        GoRoute(path: '/add-recipe', builder: (context, state) => const AddRecipeScreen(initialText: _caption)),
        GoRoute(path: '/recipes', builder: (context, state) => const Scaffold(body: Text('list'))),
        GoRoute(path: '/recipes/:id', builder: (context, state) => const Scaffold(body: Text('recipe page'))),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev))],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await _settle(tester);

    await tester.tap(find.text(SS7.parse));
    // The catalog loads from assets first: on a busy machine that takes longer than one wait.
    for (var i = 0; i < 40; i++) {
      await _settle(tester);
      if (find.text(SS7.previewTitle).evaluate().isNotEmpty) break;
    }

    // The preview shows the link as its own line, and the link is not a step.
    expect(find.text(SS7.previewTitle), findsOneWidget);
    expect(find.text(SS7.videoLine(_tiktok)), findsOneWidget);
    expect(find.textContaining('tiktok.com'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('preview_save')));
    await _settle(tester);
    expect(find.text('recipe page'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('own_recipes_v1')!) as List<dynamic>;
    expect(saved, hasLength(1));
    final recipe = saved.single as Map<String, dynamic>;
    expect(recipe['video'], _tiktok);
    expect(recipe['title'], 'Найсмачніші млинці на молоці!');
    final steps = recipe['steps'] as List<dynamic>;
    expect(steps.any((s) => (s as String).contains('tiktok')), isFalse);
  });

  test('socialVideoUrl: Instagram link is found, trailing punctuation dropped', () {
    expect(socialVideoUrl('Смотри https://www.instagram.com/reel/Cabc123/.'),
        'https://www.instagram.com/reel/Cabc123/');
    expect(socialVideoUrl('https://instagram.com/p/XyZ/'), 'https://instagram.com/p/XyZ/');
    expect(socialVideoUrl('https://example.com/recipe'), isNull);
  });
}
