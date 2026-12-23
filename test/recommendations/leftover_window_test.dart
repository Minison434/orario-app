import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recommendations/data/recommendation_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Suggestions depend on the leftovers of the plan that is on screen today,
  // not on how old the plan's first entry is.
  final today = DateTime.utc(2026, 12, 21); // Monday
  final oldDay = DateTime.utc(2026, 9, 12); // 100 days before today

  Future<Set<String>> suggestionsFor(List<DateTime> days) async {
    SharedPreferences.setMockInitialValues({});
    final container = ProviderContainer(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(today),
      ],
    );
    container.listen(recommendationsProvider, (_, _) {});
    await container.read(seedDataProvider.future);
    await container.read(mealPlanProvider.future);
    for (final day in days) {
      await container.read(mealPlanProvider.notifier).add(
            date: day,
            meal: MealType.dinner,
            recipeId: 'borscht',
          );
    }
    final ids = {
      for (final s in container.read(recommendationsProvider)) s.recipe.id,
    };
    container.dispose();
    return ids;
  }

  test(
    'an old entry does not change the suggestions for this week',
    () async {
      final onlyThisWeek = await suggestionsFor([today]);
      final withOldEntry = await suggestionsFor([oldDay, today]);

      expect(onlyThisWeek, isNotEmpty);
      expect(withOldEntry, onlyThisWeek);
    },
    timeout: const Timeout(Duration(seconds: 60)),
  );
}
