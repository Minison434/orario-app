import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s7.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/router/app_router.dart';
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

Future<Map<String, dynamic>> _stored() async {
  final prefs = await SharedPreferences.getInstance();
  return (jsonDecode(prefs.getString('own_recipes_v1')!) as List<dynamic>).single as Map<String, dynamic>;
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('saved lines are shown when editing and resolved; lines over the limit are kept', (tester) async {
    SharedPreferences.setMockInitialValues({
      'own_recipes_v1': jsonEncode([
        {
          'id': 'own_1',
          'title': 'Паста',
          'servings': 2,
          'minutes': 20,
          'lines': [
            {'id': 'own_p_1', 'amount': 200, 'unit': 'g'},
          ],
          'steps': ['Зваріть.'],
          'customs': {'own_p_1': 'Паста'},
          'skipped': ['арахіс трохи', 'сіль за смаком'],
        },
      ]),
    });
    await tester.binding.setSurfaceSize(const Size(420, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const config = AppConfig(flavor: Flavor.dev);

    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [appConfigProvider.overrideWithValue(config)],
      child: const OrarioApp(),
    ));
    await _settle(tester);
    ProviderScope.containerOf(tester.element(find.byType(OrarioApp))).read(routerProvider).push('/own-recipe/own_1');
    await _settle(tester);
    expect(find.text('арахіс трохи'), findsOneWidget);
    expect(find.text('сіль за смаком'), findsOneWidget);
    await tester.tap(find.byTooltip(SS7.dismissLine).last);
    await _settle(tester);
    await tester.tap(find.text(S.ownSave));
    await _settle(tester);
    expect((await _stored())['skipped'], ['арахіс трохи']);

    // A new recipe with a full list of products: a pasted line is not lost.
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [appConfigProvider.overrideWithValue(config)],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: OwnRecipeForm(
          draft: RecipeDraft(
            id: 'own_2',
            source: const RecipeSource(SourceKind.text),
            title: 'Салат',
            steps: const ['Наріжте.'],
            lines: [
              for (var i = 0; i < maxLines; i++)
                DraftLine(id: 'own_p_$i', name: 'Продукт $i', amount: 1, unit: Unit.g),
            ],
          ),
        ),
      ),
    ));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('paste_text')));
    await _settle(tester);
    await tester.enterText(find.byKey(const ValueKey('paste_field')), 'Інгредієнти:\n200 г арахісу');
    await tester.tap(find.byKey(const ValueKey('paste_confirm')));
    await _settle(tester);
    expect(find.text('арахісу 200 г'), findsOneWidget);
  });
}
