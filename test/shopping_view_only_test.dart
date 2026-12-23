import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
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

  testWidgets('a guest sees the list but cannot mark items, with a note', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
        canMarkPurchasedProvider.overrideWithValue(false),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    await tester.tap(find.text(S.shopping).last);
    await _settle(tester);

    expect(find.text(S.viewOnlyList), findsOneWidget);
    final tile = tester.widget<CheckboxListTile>(find.byType(CheckboxListTile).first);
    expect(tile.onChanged, isNull);
  });
}
