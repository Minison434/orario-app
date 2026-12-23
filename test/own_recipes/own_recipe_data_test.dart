import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_own.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/own_recipes/data/own_recipes_providers.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/meal_suitability.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _storageKey = 'own_recipes_v1';
const _corruptKey = 'own_recipes_v1_corrupt';

/// A valid recipe of one's own without a storage info (so no category).
OwnRecipe _recipe({
  String id = 'own_1',
  String title = 'Мій борщ',
  Set<MealType>? meals,
  RecipeSource? source,
  DateTime? createdAt,
  OwnVessel? vessel,
}) =>
    OwnRecipe(
      id: id,
      title: title,
      servings: 4,
      minutes: 60,
      lines: const [OwnLine(ingredientId: 'beet', amount: 300, unit: Unit.g)],
      steps: const ['Зваріть бульйон.'],
      meals: meals,
      source: source,
      createdAt: createdAt,
      vessel: vessel,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  // Audit: an own recipe without storage gets no categories, so it fits no meal
  // unless the person said when it is eaten.
  test('an own recipe suits at least one meal', () {
    final r = _recipe(meals: {MealType.lunch}).toRecipe();
    expect(suitsMeal(MealType.lunch, r), isTrue);
    expect(suitsMeal(MealType.breakfast, r), isFalse);
  });

  // Audit: a recipe over the title limit is dropped on load, although the
  // app itself only checks the limit when saving.
  test('a recipe over a limit is kept when loading', () {
    final json = '[{"id":"own_1","title":"${'x' * 70}","servings":2,"minutes":10,'
        '"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":["раз"]}]';
    expect(readOwnRecipes(json).recipes, hasLength(1));
  });

  // Audit: broken stored data is overwritten by the next save; it must be kept
  // under a separate key first.
  test('broken stored data survives the next save', () async {
    SharedPreferences.setMockInitialValues({_storageKey: 'not json'});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(ownRecipesProvider.future);
    expect(await c.read(ownRecipesProvider.notifier).save(_recipe()), isTrue);

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(_corruptKey), 'not json');
  });

  // Audit: saving before the list is loaded starts from an empty list and
  // overwrites the stored recipes.
  test('saving before loading keeps the stored recipes', () async {
    SharedPreferences.setMockInitialValues({_storageKey: encodeOwnRecipes([_recipe()])});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    // Deliberately no await of ownRecipesProvider.future here.
    await c.read(ownRecipesProvider.notifier).save(_recipe(id: 'own_2'));

    final prefs = await SharedPreferences.getInstance();
    final ids = readOwnRecipes(prefs.getString(_storageKey)).recipes.map((r) => r.id).toList();
    expect(ids, containsAll(['own_1', 'own_2']));
  });

  test('an old-format list (no new keys) reads fully with the new fields empty', () {
    const json = '['
        '{"id":"own_1","title":"Добрий","servings":2,"minutes":10,"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":["раз"]},'
        '{"id":"own_2","title":"Мій борщ","servings":4,"minutes":60,"emoji":"🍲",'
        '"lines":[{"id":"beet","amount":300,"unit":"g"},{"id":"own_p_9","amount":1.5,"unit":"pcs"}],'
        '"steps":["Зваріть."],"storage":{"fridge":4,"freezer":90},"video":"https://a.bc/d",'
        '"customs":{"own_p_9":"Кінза"},"photo":"abc_1.jpg"}'
        ']';
    final read = readOwnRecipes(json);
    expect(read.damaged, isFalse);
    expect(read.recipes.map((r) => r.id), ['own_1', 'own_2']);
    final second = read.recipes[1];
    expect(second.storage!.freezerDays, 90);
    expect(second.videoUrl, 'https://a.bc/d');
    expect(second.customs['own_p_9'], 'Кінза');
    expect(second.photo, 'abc_1.jpg');
    for (final r in read.recipes) {
      expect(r.meals, isNull);
      expect(r.source, isNull);
      expect(r.createdAt, isNull);
      expect(r.vessel, isNull);
      expect(r.needsFix, isFalse);
    }
  });

  test('meals, source, createdAt and vessel survive saving and loading', () {
    final list = [
      _recipe(
        meals: {MealType.lunch, MealType.dinner},
        source: const RecipeSource(SourceKind.site, url: 'https://ex.com/a'),
        createdAt: DateTime.utc(2026, 12, 1, 10),
        vessel: OwnVessel.pot,
      ),
      _recipe(id: 'own_2', meals: const {}, source: const RecipeSource(SourceKind.manual)),
    ];
    final back = readOwnRecipes(encodeOwnRecipes(list)).recipes;
    expect(back[0].meals, {MealType.lunch, MealType.dinner});
    expect(back[0].source!.kind, SourceKind.site);
    expect(back[0].source!.url, 'https://ex.com/a');
    expect(back[0].createdAt, DateTime.utc(2026, 12, 1, 10));
    expect(back[0].vessel, OwnVessel.pot);
    // An empty set is kept as "none", not as "not said".
    expect(back[1].meals, isNotNull);
    expect(back[1].meals, isEmpty);
    expect(back[1].source!.kind, SourceKind.manual);
    expect(back[1].source!.url, isNull);
    expect(back[1].createdAt, isNull);
  });

  test('unknown values in the new keys do not drop the recipe', () {
    const json = '[{"id":"own_1","title":"Борщ","servings":2,"minutes":10,'
        '"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":["раз"],'
        '"meals":["brunch","lunch"],"source":{"kind":"tiktok","url":"https://ex.com"},'
        '"created":"не дата","vessel":"cup"}, '
        '{"id":"own_2","title":"Борщ","servings":2,"minutes":10,'
        '"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":["раз"],'
        '"meals":"lunch","source":{"kind":"site","url":"javascript:x"}}]';
    final read = readOwnRecipes(json);
    expect(read.damaged, isFalse);
    expect(read.recipes.map((r) => r.id), ['own_1', 'own_2']);
    final first = read.recipes[0];
    expect(first.meals, {MealType.lunch});
    expect(first.source, isNull);
    expect(first.createdAt, isNull);
    expect(first.vessel, isNull);
    final second = read.recipes[1];
    expect(second.meals, isNull);
    expect(second.source!.kind, SourceKind.site);
    expect(second.source!.url, isNull);
  });

  test('a recipe over the title limit is kept, marked, and survives saving', () {
    final long = _recipe(title: 'x' * 70);
    final back = readOwnRecipes(encodeOwnRecipes([long])).recipes.single;
    expect(back.needsFix, isTrue);
    expect(back.problem, SOwn.titleTooLong(maxTitleLength));
    expect(readOwnRecipes(encodeOwnRecipes([long])).damaged, isFalse);
  });

  test('a recipe that fails the check can still be shown as a recipe', () {
    const json = '[{"id":"own_1","title":"Борщ","servings":0,"minutes":10,'
        '"lines":[{"id":"beet","amount":100,"unit":"g"},{"id":"salt","amount":0,"unit":"g"}],'
        '"steps":["раз"],"video":"javascript:x"}]';
    final r = readOwnRecipes(json).recipes.single;
    expect(r.needsFix, isTrue);
    final recipe = r.toRecipe();
    expect(recipe.servings, 1);
    expect(recipe.videoUrl, isNull);
    expect(recipe.ingredients.map((i) => i.ingredientId), ['beet']);
  });

  test('broken JSON: the list is empty and the raw copy is kept without a save', () async {
    SharedPreferences.setMockInitialValues({_storageKey: 'not json'});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    expect(await c.read(ownRecipesProvider.future), isEmpty);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(_corruptKey), 'not json');
  });

  test('one broken entry next to a good one: the good one is kept, the raw copy is saved', () async {
    const raw = '[{"id":"own_1","title":"Борщ","servings":2,"minutes":10,'
        '"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":["раз"]},{"nonsense":true}]';
    SharedPreferences.setMockInitialValues({_storageKey: raw});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    final list = await c.read(ownRecipesProvider.future);
    expect(list.map((r) => r.id), ['own_1']);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(_corruptKey), raw);
  });

  test('a second, different damage goes to the next corrupt key', () async {
    const first = 'not json';
    const second = '[{"nonsense":true}]';
    SharedPreferences.setMockInitialValues({_storageKey: second, _corruptKey: first});
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(ownRecipesProvider.future);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(_corruptKey), first);
    expect(prefs.getString('${_corruptKey}_2'), second);
  });

  test('a new recipe gets its creation time on save', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(ownRecipesProvider.future);
    await c.read(ownRecipesProvider.notifier).save(_recipe());
    expect(c.read(ownRecipesProvider).value!.single.createdAt, isNotNull);
  });

  test('editing keeps the old meals, source, creation time and vessel', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(ownRecipesProvider.future);
    final n = c.read(ownRecipesProvider.notifier);
    final created = DateTime.utc(2026, 1, 2);
    await n.save(_recipe(
      meals: {MealType.lunch},
      source: const RecipeSource(SourceKind.manual),
      createdAt: created,
      vessel: OwnVessel.pan,
    ));
    await n.save(_recipe(title: 'Інший борщ'));
    final r = c.read(ownRecipesProvider).value!.single;
    expect(r.title, 'Інший борщ');
    expect(r.meals, {MealType.lunch});
    expect(r.source!.kind, SourceKind.manual);
    expect(r.createdAt, created);
    expect(r.vessel, OwnVessel.pan);
  });

  test('editing with empty meals clears the meals', () async {
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await c.read(ownRecipesProvider.future);
    final n = c.read(ownRecipesProvider.notifier);
    await n.save(_recipe(meals: {MealType.lunch}));
    await n.save(_recipe(meals: const {}));
    expect(c.read(ownRecipesProvider).value!.single.meals, isEmpty);
  });
}
