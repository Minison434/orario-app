import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_common.dart';
import 'package:my_app/core/l10n/s_own.dart';
import 'package:my_app/core/l10n/s_s7.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/router/app_router.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/data/own_recipes_providers.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/own_recipes/presentation/own_recipe_form.dart';
import 'package:my_app/features/own_recipes/presentation/recipe_draft.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

class _Broken extends OwnRecipesNotifier {
  @override
  Future<List<OwnRecipe>> build() async => throw StateError('broken');
}

bool _fail = false;

class _Flaky extends OwnRecipesNotifier {
  @override
  Future<bool> save(OwnRecipe recipe) {
    if (_fail) throw StateError('no disk');
    return super.save(recipe);
  }
}

/// A recipe as an older version stored it: an emoji, no meals, no vessel.
const _old = {
  'id': 'own_1',
  'title': 'Стара паста',
  'servings': 2,
  'minutes': 20,
  'emoji': '🍝',
  'lines': [
    {'id': 'own_p_1', 'amount': 200, 'unit': 'g'},
  ],
  'steps': ['Зваріть.'],
  'customs': {'own_p_1': 'Паста'},
};

Future<Map<String, dynamic>> _stored() async {
  final prefs = await SharedPreferences.getInstance();
  final list = jsonDecode(prefs.getString('own_recipes_v1')!) as List<dynamic>;
  expect(list, hasLength(1));
  return list.single as Map<String, dynamic>;
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('form states, leaving with changes, a failed save, saved fields, large text', (tester) async {
    SharedPreferences.setMockInitialValues({'own_recipes_v1': jsonEncode([_old])});
    await tester.binding.setSurfaceSize(const Size(420, 2600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    const config = AppConfig(flavor: Flavor.dev);

    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      retry: (_, _) => null,
      overrides: [
        appConfigProvider.overrideWithValue(config),
        ownRecipesProvider.overrideWith(_Broken.new),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);
    ProviderScope.containerOf(tester.element(find.byType(OrarioApp))).read(routerProvider).push('/own-recipe/own_1');
    await _settle(tester);
    expect(find.text(SCommon.retry), findsOneWidget);
    expect(find.text(S.ownSave), findsNothing);

    await tester.pumpWidget(ProviderScope(
      key: UniqueKey(),
      overrides: [
        appConfigProvider.overrideWithValue(config),
        ownRecipesProvider.overrideWith(_Flaky.new),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);
    final router = ProviderScope.containerOf(tester.element(find.byType(OrarioApp))).read(routerProvider);
    router.go('/today');
    await _settle(tester);

    router.push('/own-recipe/own_missing');
    await _settle(tester);
    expect(find.text(SS7.notFound), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);

    // Nothing changed: leaving asks nothing.
    router.push('/own-recipe/own_1');
    await _settle(tester);
    expect(find.widgetWithText(TextField, 'Стара паста'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text(SS7.leaveAsk), findsNothing);
    expect(find.text(S.ownEditTitle), findsNothing);

    router.push('/own-recipe/own_1');
    await _settle(tester);
    await tester.enterText(find.byType(TextField).first, 'Нова паста');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await _settle(tester);
    expect(find.text(SS7.leaveAsk), findsOneWidget);
    await tester.tap(find.text(SS7.stay));
    await _settle(tester);
    expect(find.widgetWithText(TextField, 'Нова паста'), findsOneWidget);

    // A failed save keeps what was typed.
    _fail = true;
    await tester.tap(find.text(S.ownSave));
    await _settle(tester);
    expect(find.text(SS7.saveFailed), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Нова паста'), findsOneWidget);
    expect((await _stored())['title'], 'Стара паста');

    // Saved without touching the meals: still not said, the emoji stays.
    _fail = false;
    await tester.tap(find.text(S.ownSave));
    await _settle(tester);
    expect(find.text(S.ownEditTitle), findsNothing);
    var saved = await _stored();
    expect(saved['title'], 'Нова паста');
    expect(saved['emoji'], '🍝');
    expect(saved.containsKey('meals'), isFalse);
    expect(saved.containsKey('vessel'), isFalse);

    router.push('/own-recipe/own_1');
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('form_more')));
    await _settle(tester);
    await tester.tap(find.text(SS7.vessel('plate')));
    await tester.tap(find.text(S.lunch));
    await _settle(tester);
    await tester.tap(find.text(S.ownSave));
    await _settle(tester);
    saved = await _stored();
    expect(saved['vessel'], 'plate');
    expect(saved['meals'], ['lunch']);
    expect(saved['emoji'], '🍝');

    // A narrow screen with large text: errors and the extra fields fit.
    await tester.binding.setSurfaceSize(const Size(320, 4000));
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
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
            lines: [DraftLine(id: 'own_p_2', name: 'Маринованіпечериці', amount: 100, unit: Unit.tbsp)],
            skipped: const ['сіль за смаком'],
          ),
        ),
      ),
    ));
    await _settle(tester);
    await tester.enterText(find.byType(TextField).at(1), '');
    await tester.tap(find.byKey(const ValueKey('form_more')));
    await _settle(tester);
    await tester.tap(find.text(S.ownSave));
    await _settle(tester);
    expect(find.descendant(of: find.byType(TextField), matching: find.text(SOwn.lineAmount)), findsOneWidget);
    expect(find.text(SOwn.noSteps), findsWidgets);
    await tester.tap(find.byTooltip(SS7.dismissLine));
    await _settle(tester);
    expect(find.text('сіль за смаком'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
