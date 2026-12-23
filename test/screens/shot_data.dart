// Fixed demo data for the screenshot generator. Nothing here is random:
// the same run always produces the same pictures.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

/// The fixed "today" of every picture: Wednesday, 14 October 2026.
final DateTime shotToday = DateTime.utc(2026, 10, 14);

/// Id of the dish without a price added by [shotWithUnpriced].
const shotUnpricedRecipeId = 'shot_unpriced';

/// The seed plus one dish whose only ingredient has no price anywhere (same as
/// in test/r3_numbers_test.dart), so a plan can hold a dish with no price.
SeedData shotWithUnpriced(SeedData s) => SeedData(
      ingredients: {
        ...s.ingredients,
        'shot_no_price': const Ingredient(
          id: 'shot_no_price',
          name: 'Тестовий продукт без ціни',
          aisle: Aisle.other,
        ),
      },
      recipes: [
        ...s.recipes,
        Recipe(
          id: shotUnpricedRecipeId,
          title: 'Страва без ціни',
          servings: 2,
          minutes: 10,
          ingredients: [
            RecipeIngredient(
              ingredientId: 'shot_no_price',
              quantity: Quantity.of(100, Unit.g),
            ),
          ],
          steps: const ['Приготувати.'],
        ),
      ],
      prices: s.prices,
    );

/// A signed-out auth repository that says it works, so the sign-in and
/// sign-up screens show their forms instead of the "unavailable" note.
class ShotAuth extends UnavailableAuthRepository {
  const ShotAuth();

  @override
  bool get isAvailable => true;
}

/// Shared app-level overrides: real seed data, fixed date, store prices.
List<Override> baseShotOverrides(SeedData seed) => [
      appConfigProvider.overrideWithValue(
        const AppConfig(flavor: Flavor.dev, priceSource: PriceSourceType.siteCollection),
      ),
      baseSeedProvider.overrideWith((ref) => seed),
      todayProvider.overrideWithValue(shotToday),
    ];

/// Loads the real seed once, outside the fake-async zone (assets need real I/O).
Future<SeedData> loadShotSeed() async {
  final container = ProviderContainer(overrides: [
    appConfigProvider.overrideWithValue(
      const AppConfig(flavor: Flavor.dev, priceSource: PriceSourceType.siteCollection),
    ),
  ]);
  try {
    return await container.read(baseSeedProvider.future);
  } finally {
    container.dispose();
  }
}

/// SharedPreferences for one picture. [full] is the filled-in household,
/// otherwise the plan, budget and saved things are empty.
Map<String, Object> shotPrefs(SeedData seed, {required bool full}) {
  if (!full) return const {};
  final ids = [for (final r in seed.recipes) r.id];
  // Three people: two adults and a child, the owner is marked as "me".
  final family = encodeFamily([
    FamilyMember.of('a', MemberType.adult, name: 'Олена').copyWith(isSelf: true),
    FamilyMember.of('b', MemberType.adult, name: 'Андрій'),
    FamilyMember.of('c', MemberType.child, name: 'Соломія'),
  ]);
  // Week 12-18 October plus the first days of the next week, three meals a day.
  final entries = <PlanEntry>[];
  for (var day = 12; day <= 20; day++) {
    final date = DateTime.utc(2026, 10, day);
    for (final (i, meal) in [MealType.breakfast, MealType.lunch, MealType.dinner].indexed) {
      final recipeId = ids[(day * 3 + i * 5) % ids.length];
      entries.add(PlanEntry(date: date, meal: meal, recipeId: recipeId, portions: 3));
    }
  }
  return {
    'meal_plan_v1': encodePlan(entries),
    'budget_base_period': 'week',
    'budget_base_kopecks': 100000, // 1000 UAH for the week
    'family_v1': family,
    'saved_recipes_v1': jsonEncode([ids[0], ids[3], ids[7]]),
    'selected_chain_v1': 'silpo',
    'food_prefs_v1': '{"allergens":["gluten"]}',
  };
}

/// Group with three people for the family group screen (in memory).
const shotGroupOwner = AuthUser(uid: 'me', displayName: 'Олена');
