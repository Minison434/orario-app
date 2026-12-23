import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('main screens do not overflow on narrow phones with large text', (tester) async {
    // Long place text and a budget make the screens as crowded as in real life.
    SharedPreferences.setMockInitialValues({
      'user_location_v1':
          '{"lat":50.45,"lon":30.52,"label":"вулиця Дуже Довга Назва Вулиці, 123, Київ","source":"address"}',
      'budget_base_period': 'month',
      'budget_base_kopecks': 1000000,
    });

    // (logical width, height, system text scale): small phone, usual phone, huge system font.
    const configs = [
      (320.0, 640.0, 1.0),
      (360.0, 740.0, 1.3),
      (360.0, 740.0, 2.0),
      (411.0, 850.0, 1.0),
    ];

    for (final (w, h, scale) in configs) {
      tester.view.physicalSize = Size(w, h);
      tester.view.devicePixelRatio = 1.0;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      // Start every size from nothing, so no old route or state is reused.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pumpWidget(ProviderScope(
        key: UniqueKey(),
        overrides: [appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev))],
        child: const OrarioApp(),
      ));
      await settle(tester);

      for (final tab in [S.navToday, S.planner, S.recipes, S.shopping, S.profile]) {
        await tester.tap(find.text(tab).last);
        await settle(tester);
        expect(tester.takeException(), isNull, reason: '$tab at ${w}x$h, text x$scale');
        // The title is shown whole, not cut to "Сьог…".
        expect(find.text(tab), findsWidgets, reason: '$tab title at ${w}x$h');
      }

      // The budget page and its dialog (period chips) on the same screen size.
      GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/budget');
      await settle(tester);
      await settle(tester);
      await tester.tap(find.text(S.changeBudget));
      await settle(tester);
      expect(tester.takeException(), isNull, reason: 'budget dialog at ${w}x$h, text x$scale');
    }
  });
}
