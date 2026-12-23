import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/auto_plan_provider.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/period_summary.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('"Скласти заново": full week, preview sum, accept keeps the past, undo restores', (tester) async {
    SharedPreferences.setMockInitialValues({
      'food_prefs_v1': '{"allergens":["gluten"]}',
    });
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final today = DateTime.utc(2026, 12, 23);
    late ProviderContainer container;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(today),
      ],
      child: Builder(builder: (context) {
        container = ProviderScope.containerOf(context);
        return const OrarioApp();
      }),
    ));
    await _settle(tester);

    // Fill the week the way "Скласти тиждень" does: the week becomes full.
    container.listen(autoPlanProvider(0), (_, _) {});
    await tester.runAsync(() async {
      await container.read(seedDataProvider.future);
      await container.read(mealPlanProvider.future);
    });
    await _settle(tester);
    final filled = container.read(autoPlanProvider(0)).result!;
    expect(filled.isComplete, isTrue, reason: 'precondition: the week gets every slot');
    await tester.runAsync(() => container.read(mealPlanProvider.notifier).addAll(filled.entries));
    await _settle(tester);
    final before = container.read(mealPlanProvider).value!.entries;

    await tester.tap(find.text(S.planner).last);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('auto_plan_button')));
    await _settle(tester);

    // Full week: only "Скласти заново", no "Інший варіант" and no "Додати в план".
    expect(find.text(S.autoPlanNothingToAdd), findsOneWidget);
    expect(find.byKey(const ValueKey('auto_plan_again')), findsOneWidget);
    expect(find.byKey(const ValueKey('auto_plan_another')), findsNothing);
    expect(find.byKey(const ValueKey('auto_plan_accept')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('auto_plan_again')));
    await _settle(tester);
    final future = [for (final e in before) if (!e.date.isBefore(today)) e];
    expect(find.text(SS2.autoPlanReplaces(future.length)), findsOneWidget);

    // The preview sum is the purchase of the week after accepting.
    final preview = container.read(autoPlanAgainProvider(0)).result!;
    final shownSum = preview.purchaseTotal;

    await tester.tap(find.byKey(const ValueKey('auto_plan_accept')));
    await _settle(tester);
    expect(find.text(S.autoPlanDone), findsOneWidget);

    final after = container.read(mealPlanProvider).value!.entries;
    final data = container.read(seedDataProvider).value!;
    final weekSum = summarizePeriod(
      plan: container.read(mealPlanProvider).value!,
      range: DateRange.week(today),
      recipes: data.recipesById,
      calculator: container.read(costCalculatorProvider)!,
      shoppingBuilder: container.read(shoppingBuilderProvider)!,
      cityId: container.read(selectedCityProvider).id,
    );
    expect(weekSum.purchaseTotal.kopecks, shownSum.kopecks, reason: 'purchases are not doubled');

    // Past days are untouched.
    bool past(PlanEntry e) => e.date.isBefore(today);
    expect({for (final e in after) if (past(e)) e.id}, {for (final e in before) if (past(e)) e.id});

    // From today on the week holds exactly the new dishes: no old one stays next to them.
    List<String> dishes(Iterable<PlanEntry> entries) =>
        [for (final e in entries) '${e.date} ${e.meal.name} ${e.recipeId}']..sort();
    expect(dishes(after.where((e) => !past(e))), dishes(preview.entries));

    // Undo brings back exactly the previous plan.
    await tester.tap(find.text(SS2.undo));
    await _settle(tester);
    final restored = container.read(mealPlanProvider).value!.entries;
    expect({for (final e in restored) e.id}, {for (final e in before) e.id});
  });
}
