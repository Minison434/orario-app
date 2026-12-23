import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

const kyiv = 'kyiv';
final observed = DateTime(2026, 10, 18);

const beet = Ingredient(id: 'beet', name: 'Буряк', aisle: Aisle.produce);
const onion = Ingredient(id: 'onion', name: 'Цибуля', aisle: Aisle.produce);
const egg = Ingredient(id: 'egg', name: 'Яйця', aisle: Aisle.dairy);
const oil = Ingredient(
  id: 'oil',
  name: 'Олія',
  aisle: Aisle.grocery,
  gramsPerLiter: 920,
);
const salt = Ingredient(id: 'salt', name: 'Сіль', aisle: Aisle.grocery);

final ingredients = {
  for (final i in [beet, onion, egg, oil, salt]) i.id: i,
};

Price price(
  String ingredientId,
  Money money,
  Quantity pack, {
  String store = 'store1',
  String city = kyiv,
  Confidence confidence = Confidence.demo,
  DateTime? at,
}) =>
    Price(
      ingredientId: ingredientId,
      storeId: store,
      cityId: city,
      price: money,
      packSize: pack,
      observedAt: at ?? observed,
      sourceType: PriceSourceType.manualCsv,
      sourceRef: 'демо',
      confidence: confidence,
    );

/// 4 servings: 600 g beet, 150 g onion, 2 tbsp oil.
final borscht = Recipe(
  id: 'borscht',
  title: 'Борщ',
  servings: 4,
  minutes: 60,
  ingredients: [
    RecipeIngredient(ingredientId: 'beet', quantity: Quantity.of(600, Unit.g)),
    RecipeIngredient(ingredientId: 'onion', quantity: Quantity.of(150, Unit.g)),
    RecipeIngredient(ingredientId: 'oil', quantity: Quantity.of(2, Unit.tbsp)),
  ],
  steps: const ['Зварити.'],
);

/// 2 servings: 250 g onion, 4 eggs.
final omelette = Recipe(
  id: 'omelette',
  title: 'Омлет',
  servings: 2,
  minutes: 15,
  ingredients: [
    RecipeIngredient(ingredientId: 'onion', quantity: Quantity.of(250, Unit.g)),
    RecipeIngredient(ingredientId: 'egg', quantity: Quantity.of(4, Unit.pcs)),
  ],
  steps: const ['Смажити.'],
);

final recipes = {borscht.id: borscht, omelette.id: omelette};

MealPlan plan(List<PlanEntry> entries) => MealPlan(entries);

/// Monday 2026-10-12 plus [day] days.
PlanEntry entry(
  String recipeId,
  int portions, {
  int day = 0,
  MealType meal = MealType.dinner,
}) =>
    PlanEntry(
      date: DateTime.utc(2026, 10, 12 + day),
      meal: meal,
      recipeId: recipeId,
      portions: portions,
    );
