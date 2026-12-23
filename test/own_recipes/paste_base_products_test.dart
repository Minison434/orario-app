import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/own_recipes/presentation/own_recipe_form.dart';
import 'package:my_app/features/own_recipes/presentation/recipe_draft.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('a pasted line does not take the id of another recipe\'s own product', (tester) async {
    // Recipe A has its own product "арахіс" (id own_p_a).
    SharedPreferences.setMockInitialValues({
      'own_recipes_v1': jsonEncode([
        {
          'id': 'own_a',
          'title': 'Арахісова паста',
          'servings': 1,
          'minutes': 5,
          'lines': [
            {'id': 'own_p_a', 'amount': 100, 'unit': 'g'},
          ],
          'steps': ['Змішайте.'],
          'customs': {'own_p_a': 'арахіс'},
        },
      ]),
    });
    await tester.binding.setSurfaceSize(const Size(420, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    // A new recipe pastes a line with the same product.
    final router = GoRouter(
      initialLocation: '/new',
      routes: [
        GoRoute(
          path: '/new',
          builder: (context, state) => OwnRecipeForm(
            draft: RecipeDraft(
              id: 'own_b',
              source: const RecipeSource(SourceKind.text),
              title: 'Нова страва',
              steps: const ['Наріжте.'],
              lines: [DraftLine(id: 'own_p_x', name: 'Сіль', amount: 1, unit: Unit.g)],
            ),
          ),
        ),
        GoRoute(path: '/recipes', builder: (context, state) => const Scaffold(body: Text('list'))),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev))],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('paste_text')));
    await _settle(tester);
    await tester.enterText(find.byKey(const ValueKey('paste_field')), 'Інгредієнти:\nарахіс - 100 г');
    await tester.tap(find.byKey(const ValueKey('paste_confirm')));
    await _settle(tester);
    await tester.tap(find.text(S.ownSave));
    await _settle(tester);

    final prefs = await SharedPreferences.getInstance();
    final saved = jsonDecode(prefs.getString('own_recipes_v1')!) as List<dynamic>;
    final created = saved.cast<Map<String, dynamic>>().singleWhere((r) => r['title'] == 'Нова страва');
    final line = (created['lines'] as List<dynamic>).cast<Map<String, dynamic>>().singleWhere(
          (l) => l['id'] != 'own_p_x',
        );
    final id = line['id'] as String;
    expect(id, isNot('own_p_a'));
    final customs = (created['customs'] as Map<String, dynamic>).cast<String, String>();
    expect(customs[id]?.toLowerCase(), 'арахіс');
  });
}
