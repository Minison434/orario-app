import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_common.dart';
import 'package:my_app/core/l10n/s_s4.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/o_sheet.dart';
import 'package:my_app/core/widgets/qty_stepper.dart';
import 'package:my_app/features/family/data/family_providers.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/plan_store.dart';
import 'package:my_app/features/planner/presentation/add_to_plan_sheet.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';

const _recipeId = 'borscht';

/// In-memory store: starts with [initial] and records every save.
class _StaticPlanStore implements PlanStore {
  _StaticPlanStore(this.initial);

  final List<PlanEntry> initial;
  final saved = <List<PlanEntry>>[];

  @override
  Stream<List<PlanEntry>> watch() => Stream.multi((c) => c.add(initial));

  @override
  Future<void> save(List<PlanEntry> entries) async => saved.add(entries);
}

final _data = SeedData(
  ingredients: const {},
  prices: const [],
  recipes: const [
    Recipe(
      id: _recipeId,
      title: 'Борщ',
      servings: 4,
      minutes: 60,
      ingredients: [],
      steps: [],
      categories: [RecipeCategory.soups],
    ),
  ],
);

/// Pumps a host screen with a button that opens the sheet; returns the list
/// that receives each result of the sheet (null when dismissed).
Future<List<PlanEntry?>> _pumpApp(
  WidgetTester tester, {
  required _StaticPlanStore store,
  bool canEdit = true,
  int defaultPortions = 2,
  String recipeId = _recipeId,
  Size size = const Size(420, 900),
  double textScale = 1,
}) async {
  final results = <PlanEntry?>[];
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(ProviderScope(
    overrides: [
      planStoreProvider.overrideWithValue(store),
      todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      seedDataProvider.overrideWith((ref) async => _data),
      canEditPlanProvider.overrideWithValue(canEdit),
      sharedPlanProvider.overrideWithValue(false),
      defaultPortionsProvider.overrideWithValue(defaultPortions),
      foodPreferencesValueProvider.overrideWithValue(FoodPreferences.defaults),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) => Center(
            child: ElevatedButton(
              key: const ValueKey('open_sheet'),
              onPressed: () async {
                final entry = await showOSheetBuilder<PlanEntry>(context, (_) => AddToPlanSheet(recipeId: recipeId));
                results.add(entry);
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    ),
  ));

  await tester.tap(find.byKey(const ValueKey('open_sheet')));
  await tester.pumpAndSettle();
  return results;
}

int _portions(WidgetTester tester) => tester.widget<QtyStepper>(find.byType(QtyStepper)).value;

void main() {
  testWidgets('adds the chosen day, meal and portions and keeps existing entries', (tester) async {
    final existing = PlanEntry(
      date: DateTime.utc(2026, 10, 14),
      meal: MealType.lunch,
      recipeId: 'oatmeal_apple',
      portions: 2,
    );
    final store = _StaticPlanStore([existing]);
    final results = await _pumpApp(tester, store: store);

    await tester.tap(find.byKey(const ValueKey('plan_day_2026-10-16')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.dinner));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(SCommon.increase));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(SCommon.increase));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('plan_add_button')));
    await tester.pumpAndSettle();

    expect(store.saved, hasLength(1));
    final saved = store.saved.single;
    expect(saved, hasLength(2));

    final kept = saved.firstWhere((e) => e.id == existing.id);
    expect(kept.date, DateTime.utc(2026, 10, 14));
    expect(kept.meal, MealType.lunch);
    expect(kept.recipeId, 'oatmeal_apple');
    expect(kept.portions, 2);

    final added = saved.firstWhere((e) => e.id != existing.id);
    expect(added.date, DateTime.utc(2026, 10, 16));
    expect(added.meal, MealType.dinner);
    expect(added.recipeId, _recipeId);
    expect(added.portions, 4);

    expect(results, hasLength(1));
    final returned = results.single!;
    expect(returned.id, added.id);
    expect(returned.date, added.date);
    expect(returned.meal, added.meal);
    expect(returned.recipeId, added.recipeId);
    expect(returned.portions, added.portions);
  });

  testWidgets('without edit rights shows the explanation and no add button', (tester) async {
    final store = _StaticPlanStore(const []);
    await _pumpApp(tester, store: store, canEdit: false);

    expect(find.text(S.viewOnlyPlan), findsOneWidget);
    expect(find.byKey(const ValueKey('plan_add_button')), findsNothing);
    expect(store.saved, isEmpty);
  });

  testWidgets('dismissing the sheet returns null and writes nothing', (tester) async {
    final store = _StaticPlanStore(const []);
    final results = await _pumpApp(tester, store: store);

    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();

    expect(results, hasLength(1));
    expect(results.single, isNull);
    expect(store.saved, isEmpty);
  });

  testWidgets('defaults: portions from defaultPortionsProvider, today, lunch for a soup', (tester) async {
    final store = _StaticPlanStore(const []);
    final results = await _pumpApp(tester, store: store, defaultPortions: 3);

    expect(_portions(tester), 3);
    expect(find.byKey(const ValueKey('plan_day_2026-10-14')), findsOneWidget);
    // 14 days from today.
    expect(find.byKey(const ValueKey('plan_day_2026-10-27')), findsOneWidget);
    expect(find.byKey(const ValueKey('plan_day_2026-10-28')), findsNothing);

    await tester.tap(find.byKey(const ValueKey('plan_add_button')));
    await tester.pumpAndSettle();

    expect(store.saved, hasLength(1));
    expect(store.saved.single, hasLength(1));
    final added = store.saved.single.single;
    expect(added.date, DateTime.utc(2026, 10, 14));
    expect(added.meal, MealType.lunch);
    expect(added.portions, 3);
    expect(results.single!.id, added.id);
  });

  testWidgets('a missing recipe cannot be added', (tester) async {
    final store = _StaticPlanStore(const []);
    await _pumpApp(tester, store: store, recipeId: 'gone');

    expect(find.text(SS4.planRecipeGone), findsOneWidget);
    final button = tester.widget<FilledButton>(find.descendant(
      of: find.byKey(const ValueKey('plan_add_button')),
      matching: find.byType(FilledButton),
    ));
    expect(button.onPressed, isNull);
  });

  testWidgets('the selected day is marked as selected for a screen reader', (tester) async {
    final handle = tester.ensureSemantics();
    await _pumpApp(tester, store: _StaticPlanStore(const []));

    Finder day(int d) => find.byKey(ValueKey('plan_day_2026-10-$d'));
    expect(tester.getSemantics(day(14)), isSemantics(isSelected: true, isButton: true));
    expect(tester.getSemantics(day(16)), isSemantics(isSelected: false));

    await tester.tap(day(16));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(day(16)), isSemantics(isSelected: true));
    expect(tester.getSemantics(day(14)), isSemantics(isSelected: false));
    handle.dispose();
  });

  testWidgets('a narrow screen with large text does not overflow', (tester) async {
    await _pumpApp(tester, store: _StaticPlanStore(const []), size: const Size(320, 800), textScale: 2);

    expect(tester.takeException(), isNull);
  });
}
