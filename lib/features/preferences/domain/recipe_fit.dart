import '../../recipes/domain/ingredient.dart';
import '../../recipes/domain/recipe.dart';
import 'food_preferences.dart';

/// Allergens a dish may contain, from its ingredients. A product the catalog
/// does not know (a person's own product) adds nothing: its allergens are unknown.
Set<Allergen> allergensOf(Recipe recipe, Map<String, Ingredient> ingredients) => {
      for (final line in recipe.ingredients) ...?ingredients[line.ingredientId]?.allergens,
    };

/// Allergens of [recipe] that the person avoids.
Set<Allergen> avoidedIn(Recipe recipe, Map<String, Ingredient> ingredients, FoodPreferences prefs) =>
    allergensOf(recipe, ingredients).intersection(prefs.allergens);

/// Equipment the dish needs that the person does not have.
Set<Equipment> missingEquipment(Recipe recipe, FoodPreferences prefs) =>
    recipe.equipment.difference(prefs.equipment);

/// A dish fits when it has none of the avoided allergens and the kitchen has
/// what it needs.
bool recipeFits(Recipe recipe, Map<String, Ingredient> ingredients, FoodPreferences prefs) =>
    avoidedIn(recipe, ingredients, prefs).isEmpty && missingEquipment(recipe, prefs).isEmpty;

/// Whether the allergens of [recipe] cannot be told: it has unread import lines, or it is
/// an own recipe with a product that is unknown or was never checked.
bool allergensUnverified(Recipe recipe, Map<String, Ingredient> ingredients) =>
    recipe.hasUnreadLines ||
    (recipe.isOwn && recipe.ingredients.any((l) => !(ingredients[l.ingredientId]?.allergensKnown ?? false)));

/// [recipeFits] for dishes the app picks by itself: a person who avoids some allergen
/// is never offered a dish with unverified allergens.
bool recipeFitsAuto(Recipe recipe, Map<String, Ingredient> ingredients, FoodPreferences prefs) =>
    recipeFits(recipe, ingredients, prefs) &&
    (prefs.allergens.isEmpty || !allergensUnverified(recipe, ingredients));
