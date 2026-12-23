import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/recommendations/presentation/leftover_suggestions.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file on purpose: asset loading in the fake async
  // zone works only in the first test of a file.
  setUp(() {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([
        PlanEntry(
          date: DateTime.utc(2026, 10, 14),
          meal: MealType.dinner,
          recipeId: 'borscht',
          portions: 2,
        ),
      ]),
    });
  });

  testWidgets('suggestions from leftovers can be added to the plan',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    await tester.tap(find.text(S.shopping).last);
    await _settle(tester);

    // Borscht leaves vegetables, oil and more: the block appears.
    final toggle = find.byKey(const ValueKey('leftovers_toggle'));
    await tester.ensureVisible(toggle);
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.textContaining('${S.fromLeftovers} · '), findsOneWidget);
    expect(find.text(S.addToPlan), findsNothing);
    await tester.tap(toggle);
    await _settle(tester);
    expect(find.text(S.addToPlan), findsWidgets);
    // Planned borscht itself is not suggested again.
    expect(find.descendant(of: find.byType(LeftoverSuggestions), matching: find.text('Борщ')),
        findsNothing);

    // Add the first suggestion: pick a date, then a meal.
    await tester.ensureVisible(find.text(S.addToPlan).first);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text(S.addToPlan).first);
    await _settle(tester);
    await tester.tap(find.text('OK'));
    await _settle(tester);
    expect(find.text(S.pickMeal), findsOneWidget);
    await tester.tap(find.text(S.lunch));
    await _settle(tester);

    expect(find.text(S.addedToPlan), findsOneWidget);
  });
}
