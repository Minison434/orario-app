import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/collections/data/collections_provider.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';
import 'package:my_app/features/own_recipes/data/own_recipes_providers.dart';
import 'package:my_app/features/own_recipes/domain/own_recipe.dart';
import 'package:my_app/features/own_recipes/presentation/own_recipe_form.dart';
import 'package:my_app/features/saved/data/saved_recipes.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/domain/storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

OwnRecipe sample({String id = 'own_1', Storage? storage, String? video, Map<String, String>? customs}) => OwnRecipe(
      id: id,
      title: 'Мій борщ',
      servings: 4,
      minutes: 60,
      emoji: '🍲',
      lines: [
        const OwnLine(ingredientId: 'beet', amount: 300, unit: Unit.g),
        const OwnLine(ingredientId: 'sunflower_oil', amount: 2, unit: Unit.tbsp),
        if (customs != null) OwnLine(ingredientId: customs.keys.first, amount: 1.5, unit: Unit.pcs),
      ],
      steps: const ['Зваріть бульйон.', 'Додайте буряк.'],
      storage: storage,
      videoUrl: video,
      customs: customs ?? const {},
    );

List<OwnLine> oneLine() => const [OwnLine(ingredientId: 'beet', amount: 100, unit: Unit.g)];

String? check({
  String title = 'Борщ',
  int servings = 4,
  int minutes = 30,
  List<OwnLine>? lines,
  List<String> steps = const ['Крок'],
  String? video,
}) =>
    validateOwnRecipe(
      title: title,
      servings: servings,
      minutes: minutes,
      lines: lines ?? oneLine(),
      steps: steps,
      videoUrl: video,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('checking a recipe before it is saved', () {
    test('a good recipe passes', () => expect(check(), isNull));

    test('the name: 2 to 60 characters', () {
      expect(check(title: ' '), isNotNull);
      expect(check(title: 'а'), isNotNull);
      expect(check(title: 'а' * 61), isNotNull);
      expect(check(title: 'а' * 60), isNull);
    });

    test('portions 1-20 and minutes 1-600', () {
      expect(check(servings: 0), isNotNull);
      expect(check(servings: 21), isNotNull);
      expect(check(minutes: 0), isNotNull);
      expect(check(minutes: 601), isNotNull);
    });

    test('at least one ingredient, each with an amount above zero', () {
      expect(check(lines: const []), isNotNull);
      expect(check(lines: const [OwnLine(ingredientId: 'beet', amount: 0, unit: Unit.g)]), isNotNull);
      expect(check(lines: const [OwnLine(ingredientId: 'beet', amount: -1, unit: Unit.g)]), isNotNull);
    });

    test('at least one non-empty step, not too long', () {
      expect(check(steps: const []), isNotNull);
      expect(check(steps: const ['  ', '']), isNotNull);
      expect(check(steps: ['а' * (maxStepLength + 1)]), isNotNull);
    });

    test('a video link must be a secure web link', () {
      expect(check(video: 'https://www.tiktok.com/@user/video/123'), isNull);
      expect(check(video: ''), isNull);
      expect(check(video: 'http://tiktok.com/x'), isNotNull);
      expect(check(video: 'javascript:alert(1)'), isNotNull);
      expect(check(video: 'file:///etc/passwd'), isNotNull);
      expect(check(video: 'просто текст'), isNotNull);
    });
  });

  group('turned into a normal recipe', () {
    test('quantities, units, own mark and picture are kept', () {
      final r = sample(video: 'https://tiktok.com/x').toRecipe();
      expect(r.isOwn, isTrue);
      expect(r.id, startsWith('own_'));
      expect(r.emoji, '🍲');
      expect(r.videoUrl, 'https://tiktok.com/x');
      expect(r.ingredients.length, 2);
      expect(r.ingredients[1].quantity, Quantity.of(2, Unit.tbsp));
      expect(r.ingredients[1].displayUnit, Unit.tbsp);
      expect(r.steps.length, 2);
      expect(r.categories, isEmpty);
    });

    test('a dish that keeps joins the prep category', () {
      final r = sample(storage: const Storage(fridgeDays: 3, freezerDays: 90)).toRecipe();
      expect(r.categories, [RecipeCategory.prep]);
      expect(r.storage!.fridgeDays, 3);
    });

    test('a product of one\'s own becomes a catalog entry without price or calories', () {
      final r = sample(customs: {'own_p_1': 'Кінза'});
      final i = r.customIngredients().single;
      expect(i.id, 'own_p_1');
      expect(i.name, 'Кінза');
      expect(i.kcalPer100g, isNull);
      expect(i.aisle, Aisle.other);
    });
  });

  test('a product added by the person goes to the shopping list without a price', () {
    final own = sample(customs: {'own_p_1': 'Кінза'});
    final recipe = own.toRecipe();
    const beet = Ingredient(id: 'beet', name: 'Буряк', aisle: Aisle.produce);
    const oil = Ingredient(id: 'sunflower_oil', name: 'Олія', aisle: Aisle.grocery, gramsPerLiter: 920);
    final builder = ShoppingListBuilder(
      priceBook: const PriceBook([]),
      ingredients: {'beet': beet, 'sunflower_oil': oil, for (final i in own.customIngredients()) i.id: i},
      recipes: {recipe.id: recipe},
    );
    final list = builder.build(
      MealPlan([PlanEntry(date: DateTime(2026, 10, 19), meal: MealType.dinner, recipeId: recipe.id, portions: 4)]),
      cityId: 'kyiv',
    );
    final coriander = list.items.firstWhere((i) => i.ingredientId == 'own_p_1');
    expect(coriander.name, 'Кінза');
    expect(coriander.issue, ShoppingIssue.noPrice);
  });

  group('saving', () {
    test('everything survives saving and loading', () {
      final list = [
        sample(),
        sample(id: 'own_2', storage: const Storage(fridgeDays: 4, freezerDays: 90), video: 'https://a.bc/d', customs: {'own_p_9': 'Кінза'}),
      ];
      final back = readOwnRecipes(encodeOwnRecipes(list)).recipes;
      expect(back.length, 2);
      expect(back[0].title, 'Мій борщ');
      expect(back[0].lines[1].unit, Unit.tbsp);
      expect(back[1].storage!.freezerDays, 90);
      expect(back[1].videoUrl, 'https://a.bc/d');
      expect(back[1].customs['own_p_9'], 'Кінза');
      expect(back[1].lines.last.amount, 1.5);
    });

    test('broken or foreign recipes are skipped; invalid ones are kept and marked for a fix', () {
      const json = '['
          '{"id":"own_1","title":"Добрий","servings":2,"minutes":10,"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":["раз"]},'
          '{"id":"borscht","title":"Чужий","servings":2,"minutes":10,"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":["раз"]},'
          '{"id":"own_3","title":"Без кроків","servings":2,"minutes":10,"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":[]},'
          '{"id":"own_4","title":"Погана одиниця","servings":2,"minutes":10,"lines":[{"id":"beet","amount":100,"unit":"pood"}],"steps":["раз"]},'
          '{"id":"own_5","title":"Небезпечне посилання","servings":2,"minutes":10,"lines":[{"id":"beet","amount":100,"unit":"g"}],"steps":["раз"],"video":"javascript:x"},'
          '{"nonsense":true}]';
      final list = readOwnRecipes(json).recipes;
      expect(list.map((r) => r.id), ['own_1', 'own_3', 'own_5']);
      expect(list.map((r) => r.needsFix), [false, true, true]);
      expect(readOwnRecipes('не json').recipes, isEmpty);
      expect(readOwnRecipes(null).recipes, isEmpty);
    });
  });

  group('the saved list', () {
    test('add, change, delete; the id of a new recipe is new', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(ownRecipesProvider.future);
      final n = c.read(ownRecipesProvider.notifier);
      final id = n.newId();
      expect(id, startsWith('own_'));

      expect(await n.save(sample(id: id)), isTrue);
      expect(c.read(ownRecipesProvider).value!.length, 1);

      // The same id replaces, it does not add.
      expect(await n.save(sample(id: id)), isTrue);
      expect(c.read(ownRecipesProvider).value!.length, 1);

      final prefs = await SharedPreferences.getInstance();
      expect(readOwnRecipes(prefs.getString('own_recipes_v1')).recipes.length, 1);

      await n.remove(id);
      expect(c.read(ownRecipesProvider).value, isEmpty);
      expect(prefs.getString('own_recipes_v1'), isNull);
    });

    test('deleting a recipe also removes it from the collections', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(ownRecipesProvider.notifier).save(sample(id: 'own_1'));
      final id = (await c.read(collectionsProvider.notifier).create('Супи')).id!;
      await c.read(collectionsProvider.notifier).addRecipe(id, 'own_1');
      await c.read(ownRecipesProvider.notifier).remove('own_1');
      expect(c.read(collectionsProvider).value!.single.recipeIds, isEmpty);
    });

    test('deleting a recipe also removes it from the saved list', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(ownRecipesProvider.future);
      await c.read(savedRecipesProvider.future);
      await c.read(ownRecipesProvider.notifier).save(sample(id: 'own_1'));
      final saved = c.read(savedRecipesProvider.notifier);
      await saved.toggle('own_1');
      await saved.toggle('other');
      expect(c.read(savedRecipesProvider).value, ['other', 'own_1']);

      await c.read(ownRecipesProvider.notifier).remove('own_1');
      expect(c.read(savedRecipesProvider).value, ['other']);
    });

    test('no more than the limit', () async {
      final c = ProviderContainer();
      addTearDown(c.dispose);
      await c.read(ownRecipesProvider.future);
      final n = c.read(ownRecipesProvider.notifier);
      for (var i = 0; i < maxOwnRecipes; i++) {
        expect(await n.save(sample(id: 'own_$i')), isTrue);
      }
      expect(await n.save(sample(id: 'own_extra')), isFalse);
      expect(c.read(ownRecipesProvider).value!.length, maxOwnRecipes);
      // Changing an existing one still works at the limit.
      expect(await n.save(sample(id: 'own_0')), isTrue);
    });
  });

  group('helpers of the form', () {
    test('the unit follows the product', () {
      const egg = Ingredient(id: 'egg', name: 'Яйця', aisle: Aisle.dairy, gramsPerPiece: 55);
      const oil = Ingredient(id: 'oil', name: 'Олія', aisle: Aisle.grocery, gramsPerLiter: 920);
      const rice = Ingredient(id: 'rice', name: 'Рис', aisle: Aisle.grocery);
      expect(defaultUnitFor(egg), Unit.pcs);
      expect(defaultUnitFor(oil), Unit.ml);
      expect(defaultUnitFor(rice), Unit.g);
      expect(defaultUnitFor(null), Unit.g);
    });

    test('amounts are read with a comma or a dot', () {
      expect(parseAmount('1,5'), 1.5);
      expect(parseAmount(' 2.25 '), 2.25);
      expect(parseAmount('abc'), isNull);
      expect(parseAmount(''), isNull);
    });
  });
}
