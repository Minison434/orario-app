import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('"Скласти тиждень": swapping a dish changes it alone and is what gets added',
      (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    late ProviderContainer container;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      ],
      child: Builder(builder: (context) {
        container = ProviderScope.containerOf(context);
        return const OrarioApp();
      }),
    ));
    await _settle(tester);

    await tester.tap(find.text(S.planner).last);
    await _settle(tester);
    await tester.tap(find.text(S.autoPlanTitle));
    await _settle(tester);

    List<String?> dishes() => tester
        .widgetList<Text>(find.byKey(const ValueKey('auto_plan_dish_title')))
        .map((t) => t.data)
        .toList();
    final before = dishes();
    await tester.tap(find.byKey(const ValueKey('swap_0')));
    await _settle(tester);
    final after = dishes();
    expect(after.length, before.length);
    expect(after.first, isNot(before.first));
    expect(after.sublist(1), before.sublist(1));

    await tester.tap(find.byKey(const ValueKey('auto_plan_accept')));
    await _settle(tester);
    final recipes = container.read(seedDataProvider).value!.recipesById;
    final added = [
      for (final e in container.read(mealPlanProvider).value!.entries) recipes[e.recipeId]!.title,
    ];
    expect(added, unorderedEquals(after));
    expect(find.text(S.autoPlanDone), findsOneWidget);

    // A narrow screen with large text: the sheet does not overflow. Only errors of
    // its own widgets count; the screen behind it is not what is checked here.
    final errors = <String>[];
    final old = FlutterError.onError!;
    FlutterError.onError = (details) {
      final text = details.toString();
      if (text.contains('auto_plan') || text.contains('day_rail')) errors.add(text);
    };
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    await tester.pump(const Duration(seconds: 8));
    await _settle(tester);
    await tester.tap(find.text(S.autoPlanTitle));
    await _settle(tester);
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.binding.setSurfaceSize(const Size(320, 640));
    await _settle(tester);
    FlutterError.onError = old;
    // The week is full after the accept above, so the sheet offers "Скласти заново" only.
    expect(find.byKey(const ValueKey('auto_plan_again')), findsOneWidget);
    expect(errors, isEmpty);
  });
}
