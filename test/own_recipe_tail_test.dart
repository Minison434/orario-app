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

const _text = '''
Млинці на молоці

Інгредієнти:
- 300 г борошна
- 500 мл молока
- сіль за смаком

Приготування:
1. Змішайте борошно з молоком.
2. Смажте по 2 хвилини з кожного боку.
''';

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('preview edit and back without changes does not ask, with a change it asks', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(400, 3000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = GoRouter(
      initialLocation: '/add-recipe',
      routes: [
        GoRoute(path: '/add-recipe', builder: (context, state) => const AddRecipeScreen(initialText: _text)),
        GoRoute(path: '/recipes', builder: (context, state) => const Scaffold(body: Text('list'))),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev))],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await _settle(tester);

    // The shared text is parsed into the preview.
    await tester.tap(find.text(SS7.parse));
    await _settle(tester);
    expect(find.text(SS7.previewTitle), findsOneWidget);

    // Edit, then back without changes: straight to the preview, no question.
    await tester.tap(find.text(SS7.edit));
    await _settle(tester);
    expect(find.text(SS7.leaveAsk), findsNothing);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text(SS7.leaveAsk), findsNothing);
    expect(find.text(SS7.previewTitle), findsOneWidget);

    // Edit again, change the title: back asks.
    await tester.tap(find.text(SS7.edit));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Млинці з молоком');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text(SS7.leaveAsk), findsOneWidget);
    await tester.tap(find.text(SS7.stay));
    await _settle(tester);
    expect(find.text(SS7.previewTitle), findsNothing);
  });
}
