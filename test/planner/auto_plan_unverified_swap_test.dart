import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/presentation/auto_plan_sheet.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

const _unverified = 'Неперевірена страва';

Recipe _recipe(String id, String title, {bool unread = false}) => Recipe(
      id: id,
      title: title,
      servings: 2,
      minutes: 30,
      ingredients: [RecipeIngredient(ingredientId: 'beet', quantity: Quantity.of(100, Unit.g))],
      steps: const ['Зваріть.'],
      isOwn: unread,
      hasUnreadLines: unread,
    );

void main() {
  testWidgets('swapping never offers an unverified dish when an allergen is avoided', (tester) async {
    SharedPreferences.setMockInitialValues({'food_prefs_v1': '{"allergens":["nuts"]}'});
    await tester.binding.setSurfaceSize(const Size(420, 1600));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        // Sunday: one day to plan.
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 18)),
        seedDataProvider.overrideWith((ref) async => SeedData(
              ingredients: const {'beet': Ingredient(id: 'beet', name: 'Буряк', aisle: Aisle.produce)},
              recipes: [_recipe('a', 'Перевірена страва'), _recipe('own_b', _unverified, unread: true)],
              prices: const [],
            )),
      ],
      child: MaterialApp(
        theme: AppTheme.light(),
        home: Consumer(builder: (context, ref, _) {
          ref.watch(seedDataProvider);
          ref.watch(mealPlanProvider);
          return Scaffold(
            body: TextButton(onPressed: () => showAutoPlanSheet(context), child: const Text('open')),
          );
        }),
      ),
    ));
    await _settle(tester);
    await tester.tap(find.text('open'));
    await _settle(tester);

    expect(find.byKey(const ValueKey('auto_plan_dish_title')), findsWidgets);
    expect(find.text(_unverified), findsNothing);
    await tester.tap(find.byKey(const ValueKey('swap_0')));
    await _settle(tester);
    expect(find.text(_unverified), findsNothing);
    expect(find.text(SS2.autoPlanNoSwap), findsOneWidget);
  });
}
