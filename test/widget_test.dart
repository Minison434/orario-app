import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s6.dart';
import 'package:my_app/core/l10n/s_s1.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

Widget _app({SeedData? seed}) => ProviderScope(
      overrides: [
        appConfigProvider
            .overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        if (seed != null) baseSeedProvider.overrideWith((ref) => seed),
      ],
      child: const OrarioApp(),
    );

/// Colour of the clock and icons on top of the screen, set for every page.
Brightness? _statusIcons(WidgetTester tester) => tester
    .widget<AnnotatedRegion<SystemUiOverlayStyle>>(find.byType(AnnotatedRegion<SystemUiOverlayStyle>).first)
    .value
    .statusBarIconBrightness;

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('starts on planner and switches tabs', (tester) async {
    await tester.pumpWidget(_app());
    // Seed assets load through real async IO, so wait outside fake time.
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pump(const Duration(milliseconds: 500));

    // The app starts on "Today": nothing is planned yet.
    expect(find.text(SS1.emptyWeekTitle), findsOneWidget);

    await tester.tap(find.text(S.planner).last);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(SegmentedButton<PlanPeriod>), findsOneWidget);

    await tester.tap(find.text(S.recipes).last);
    await tester.pump();
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 300)));
    await tester.pumpAndSettle();
    expect(find.byType(SearchBar), findsOneWidget);

    await tester.tap(find.text(S.shopping).last);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(SS6.planEmptyTitle), findsOneWidget);

    // Profile tab; the budget page opens from its list.
    await tester.tap(find.text(S.profile).last);
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(S.accountGuest), findsOneWidget);
    await tester.ensureVisible(find.text(S.budget));
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tap(find.text(S.budget));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text(S.setBudget), findsOneWidget);
  });

  testWidgets('settings screen switches theme mode', (tester) async {
    // Assets cannot be read here (not the first test), and the skeleton of
    // "Today" pulses until the catalogue is there: give it an empty one.
    await tester.pumpWidget(_app(seed: const SeedData(ingredients: {}, recipes: [], prices: [])));
    await tester.pumpAndSettle();

    // Settings open from the profile tab, not from every screen.
    expect(find.byTooltip(S.settings), findsNothing);
    await tester.tap(find.text(S.profile).last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text(S.settings, skipOffstage: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text(S.settings));
    await tester.pumpAndSettle();
    expect(find.text(S.theme), findsOneWidget);

    expect(_statusIcons(tester), Brightness.dark);
    await tester.tap(find.text(S.themeDark));
    await tester.pumpAndSettle();
    expect(_statusIcons(tester), Brightness.light);

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
  });
}
