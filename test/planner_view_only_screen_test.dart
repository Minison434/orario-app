import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s2.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('a person who may only look sees no ways to change the plan', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    final container = ProviderContainer(overrides: [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
      canEditPlanProvider.overrideWithValue(false),
    ]);
    addTearDown(container.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const OrarioApp()));
    await _settle(tester);
    await tester.tap(find.text(S.planner).last);
    await _settle(tester);

    void nothingToChange() {
      expect(find.byKey(const ValueKey('auto_plan_button')), findsNothing);
      expect(find.byTooltip(SS2.more), findsNothing);
      expect(find.textContaining('+ '), findsNothing);
      expect(find.textContaining('Додати '), findsNothing);
      expect(find.byIcon(Icons.add_rounded), findsNothing);
      expect(find.text(SS2.autoFill), findsNothing);
      expect(find.text(SS2.chooseTemplate), findsNothing);
    }

    expect(find.text('12–18 жовтня 2026'), findsOneWidget);
    nothingToChange();

    await tester.tap(find.text(S.periodDay));
    await _settle(tester);
    expect(find.text('Середа, 14 жовтня'), findsOneWidget);
    nothingToChange();
  });
}
