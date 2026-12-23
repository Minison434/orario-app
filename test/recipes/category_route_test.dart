import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/router/app_router.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/presentation/category_labels.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// One burger: the row of the main categories has no burgers, so the test opens "all" first.
final _seed = SeedData(
  ingredients: const {},
  recipes: [
    Recipe(
      id: 'test_burger',
      title: 'Тестовий бургер',
      servings: 2,
      minutes: 30,
      ingredients: const [],
      steps: const [],
      categories: const [RecipeCategory.burgers],
    ),
  ],
  prices: const [],
);

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a category opens inside the tabs and back returns to recipes',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1800));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final router = createRouter();
    addTearDown(router.dispose);
    await tester.pumpWidget(ProviderScope(
      overrides: [seedDataProvider.overrideWith((ref) async => _seed)],
      child: MaterialApp.router(theme: AppTheme.light(), routerConfig: router),
    ));
    router.go('/recipes');
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    final burgers = categoryLabel(RecipeCategory.burgers);
    await tester.tap(find.byKey(const ValueKey('all_categories')));
    await tester.pump();
    await tester.tap(find.text(burgers).first);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(router.routerDelegate.currentConfiguration.uri.path, '/recipes/category/burgers');
    expect(find.text(burgers), findsWidgets);
    expect(find.byType(NavigationBar), findsOneWidget);

    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));

    expect(router.routerDelegate.currentConfiguration.uri.path, '/recipes');
    expect(find.byType(NavigationBar), findsOneWidget);
  });
}
