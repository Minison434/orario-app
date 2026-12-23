import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s4.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/preferences/presentation/dish_warnings.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

const _unread = 'Алергени не перевірено: є нерозпізнані рядки';

const _ingredients = {
  'beet': Ingredient(id: 'beet', name: 'Буряк', aisle: Aisle.produce),
  // A dictionary product: not in the catalog, but checked.
  'own_p_k_x': Ingredient(id: 'own_p_k_x', name: 'Гливи', aisle: Aisle.produce),
  'own_p_1': Ingredient(id: 'own_p_1', name: 'Мій соус', aisle: Aisle.other, allergensKnown: false),
};

Recipe _recipe(String product, {bool unread = false}) => Recipe(
      id: 'own_1',
      title: 'Страва',
      servings: 2,
      minutes: 30,
      ingredients: [RecipeIngredient(ingredientId: product, quantity: Quantity.of(100, Unit.g))],
      steps: const ['Зваріть.'],
      isOwn: true,
      hasUnreadLines: unread,
    );

Future<void> _show(WidgetTester tester, Recipe recipe, {bool detailed = false, bool avoid = false}) async {
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    overrides: [
      seedDataProvider.overrideWith((ref) async => const SeedData(ingredients: _ingredients, recipes: [], prices: [])),
      foodPreferencesValueProvider.overrideWithValue(
        avoid ? const FoodPreferences(allergens: {Allergen.nuts}) : FoodPreferences.defaults,
      ),
    ],
    child: MaterialApp(theme: AppTheme.light(), home: Scaffold(body: DishWarnings(recipe: recipe, detailed: detailed))),
  ));
  await tester.pump();
  await tester.pump();
}

void main() {
  testWidgets('the note about unchecked allergens', (tester) async {
    for (final detailed in [true, false]) {
      await _show(tester, _recipe('own_p_1'), detailed: detailed, avoid: true);
      expect(find.text(SS4.allergensUnchecked), findsOneWidget);
      expect(find.text(_unread), findsNothing);

      await _show(tester, _recipe('beet', unread: true), detailed: detailed, avoid: true);
      expect(find.text(_unread), findsOneWidget);
      expect(find.text(SS4.allergensUnchecked), findsNothing);

      for (final product in ['beet', 'own_p_k_x']) {
        await _show(tester, _recipe(product), detailed: detailed, avoid: true);
        expect(find.byIcon(Icons.warning_amber_rounded), findsNothing, reason: product);
      }
    }
    await _show(tester, _recipe('beet', unread: true), detailed: true);
    expect(find.text(_unread), findsOneWidget);
    await _show(tester, _recipe('beet', unread: true));
    expect(find.byIcon(Icons.warning_amber_rounded), findsNothing);
  });
}
