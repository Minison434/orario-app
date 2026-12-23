import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s3.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/recipes/presentation/catalog/recipe_list_card.dart';
import 'package:my_app/features/saved/data/saved_recipes.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  test('parseSaved: damaged data, duplicates and the limit', () {
    expect(parseSaved(null), isEmpty);
    expect(parseSaved('nope'), isEmpty);
    expect(parseSaved('{"a":1}'), isEmpty);
    expect(parseSaved('["a","a","",5,"b"]'), ['a', 'b']);
    final many = '[${List.generate(600, (i) => '"r$i"').join(',')}]';
    expect(parseSaved(many).length, maxSavedRecipes);
  });

  test('toggle saves newest first, removes, survives a restart', () async {
    SharedPreferences.setMockInitialValues({});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(savedRecipesProvider.future);
    final n = c.read(savedRecipesProvider.notifier);
    await n.toggle('borscht');
    await n.toggle('oatmeal_apple');
    expect(c.read(savedRecipesProvider).value, ['oatmeal_apple', 'borscht']);

    final again = ProviderContainer();
    addTearDown(again.dispose);
    expect(await again.read(savedRecipesProvider.future), ['oatmeal_apple', 'borscht']);

    await n.toggle('borscht');
    expect(c.read(savedSetProvider), {'oatmeal_apple'});
  });

  // Single widget test per file: asset loading works in the first test only.
  testWidgets('bookmark in the recipe, filter "Збережені" in the catalog', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev))],
      child: const OrarioApp(),
    ));
    await _settle(tester);
    await tester.tap(find.text(S.recipes).last);
    await _settle(tester);

    // Nothing saved: the filter explains how to save.
    expect(find.text(SS3.queue(0)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('only_saved')));
    await _settle(tester);
    expect(find.text(SS3.queueEmpty), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('only_saved')));
    await _settle(tester);

    // The bookmark of a card saves the recipe without opening it, and removes it.
    final id = tester.widget<RecipeListCard>(find.byType(RecipeListCard).first).recipe.id;
    final bookmark = find.byKey(ValueKey('bookmark_$id'));
    await tester.tap(bookmark);
    await _settle(tester);
    expect(find.text(SS3.queue(1)), findsOneWidget);
    expect(find.byKey(const ValueKey('save_recipe')), findsNothing);
    final container = ProviderScope.containerOf(tester.element(bookmark));
    expect(container.read(savedSetProvider), {id});
    await tester.tap(bookmark);
    await _settle(tester);
    expect(find.text(SS3.queue(0)), findsOneWidget);

    // Open the first recipe and bookmark it.
    await tester.tap(find.byType(RecipeListCard).first);
    await _settle(tester);
    expect(find.byTooltip(S.savedAdd), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('save_recipe')));
    await _settle(tester);
    expect(find.byTooltip(S.savedRemove), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await _settle(tester);

    // The catalog now shows exactly that one recipe under the filter.
    expect(find.text(SS3.queue(1)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('only_saved')));
    await _settle(tester);
    expect(find.byType(RecipeListCard), findsOneWidget);
  });
}
