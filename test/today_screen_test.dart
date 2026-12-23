import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s1.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/money/money_format.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/budget/presentation/budget_screen.dart';
import 'package:my_app/features/family/presentation/family_screen.dart';
import 'package:my_app/features/planner/data/plan_codec.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/stores/data/location_providers.dart';
import 'package:my_app/features/stores/domain/store_location.dart';
import 'package:my_app/features/stores/domain/user_location.dart';
import 'package:my_app/features/today/presentation/today_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'screens/shot_data.dart';

final _today = DateTime.utc(2026, 10, 14);

SeedData? _seed;

PlanEntry _entry(int day, MealType meal, String recipeId) => PlanEntry(
      date: DateTime.utc(2026, 10, day),
      meal: meal,
      recipeId: recipeId,
      portions: 2,
    );

Map<String, Object> _prefs(List<PlanEntry> plan) => {
      'meal_plan_v1': encodePlan(plan),
      'budget_week_kopecks': 100000, // 1000 UAH
    };

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> _surface(WidgetTester tester, Size size) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
}

List<Override> _base() => [
      appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
      todayProvider.overrideWithValue(_today),
    ];

/// The app with the seed loaded outside the fake async zone (not for the first test).
Future<void> _launchSeeded(
  WidgetTester tester, {
  List<Override> overrides = const [],
  Size size = const Size(420, 1600),
}) async {
  await _surface(tester, size);
  _seed ??= (await tester.runAsync(loadShotSeed))!;
  await tester.pumpWidget(ProviderScope(
    overrides: [
      ..._base(),
      baseSeedProvider.overrideWith((ref) => _seed!),
      ...overrides,
    ],
    child: const OrarioApp(),
  ));
  await _settle(tester);
}

Override _clock(int hour, [int minute = 0]) =>
    clockProvider.overrideWithValue(() => DateTime(2026, 10, 14, hour, minute));

Finder _cookIn(String title) => find.descendant(
      of: find.widgetWithText(OCard, title),
      matching: find.widgetWithText(FilledButton, SS1.cook),
    );

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(_prefs([
      _entry(14, MealType.breakfast, 'oatmeal_apple'),
      // Another day of the same week: counts for the week budget only.
      _entry(16, MealType.dinner, 'borscht'),
    ]));
  });

  // Must stay first: only here the app loads its own assets.
  testWidgets('Today: date, cost, meals, week line, leftovers', (tester) async {
    // The seed for the further tests: assets can only be read in the first one.
    _seed = await tester.runAsync(loadShotSeed);
    await _surface(tester, const Size(420, 1600));
    await tester.pumpWidget(ProviderScope(overrides: _base(), child: const OrarioApp()));
    await _settle(tester);

    // Starts on the Today tab with the date and the hero card.
    expect(find.text('середа, 14 жовтня · Київ'), findsOneWidget);
    expect(find.byTooltip(SS1.place('Київ')), findsOneWidget);
    expect(find.text(SS1.heroLabel), findsOneWidget);
    expect(find.textContaining(S.dishesCount(1)), findsOneWidget);
    // The price note appears once, at the bottom.
    expect(find.textContaining('демо-ціна'), findsOneWidget);

    // Today's dish only (30,56 UAH), not the borscht of Friday: the hero sum
    // and the line of the dish.
    expect(find.text(Money.uah(30, 56).uahShort), findsOneWidget);
    expect(find.text('2 порції · ${Money.uah(30, 56).uahShort}'), findsOneWidget);

    // The breakfast dish is listed, the other meals offer "add".
    expect(find.text('Вівсянка з яблуком'), findsOneWidget);
    expect(find.text(S.breakfast), findsOneWidget);
    expect(find.text(SS1.addBreakfast), findsNothing);
    expect(find.text(SS1.addLunch), findsOneWidget);
    expect(find.text(SS1.addDinner), findsOneWidget);
    expect(find.text(SS1.addSnack), findsNothing);

    // Two quiet rows: calories, and the week purchase against 1000 UAH.
    // Oatmeal for 2 portions is about 748 kcal.
    final container = ProviderScope.containerOf(tester.element(find.byType(TodayScreen)));
    final week = container.read(periodSummaryForProvider(DateRange.week(_today)))!;
    final day = container.read(periodSummaryForProvider(DateRange.day(_today)))!;
    expect(week.purchaseTotal.kopecks, greaterThan(day.purchaseTotal.kopecks));
    final spent = formatUah(week.purchaseTotal, withKopecks: false, withCurrency: false);
    expect(find.text('Калорії: ≈ 748 з 2\u00A0000'), findsOneWidget);
    expect(find.text('Тиждень: $spent з 1\u00A0000 грн'), findsOneWidget);
    expect(find.textContaining('понад бюджет на'), findsNothing);

    // No "buy today" row any more; the leftovers of the week's shopping stay.
    expect(find.textContaining('Купити на сьогодні'), findsNothing);
    expect(find.textContaining('Із залишків можна приготувати'), findsOneWidget);

    // Adding a dish for lunch updates today's count.
    await tester.tap(find.text(SS1.addLunch));
    await _settle(tester);
    expect(find.text(S.chooseDish), findsOneWidget);
    await tester.tap(find.text('Омлет із сиром').last);
    await _settle(tester);
    expect(find.textContaining(S.dishesCount(2)), findsOneWidget);
    expect(find.text('Омлет із сиром'), findsOneWidget);

    // "Open day" jumps to the plan in day view for today.
    await tester.tap(find.text(SS1.openDay));
    await _settle(tester);
    expect(find.text('Середа, 14 жовтня'), findsOneWidget);
  });

  for (final (hour, title) in [(7, 'Вівсянка з яблуком'), (19, 'Борщ')]) {
    testWidgets('one "cook" button, on the meal nearest to $hour:00', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs([
        _entry(14, MealType.breakfast, 'oatmeal_apple'),
        _entry(14, MealType.dinner, 'borscht'),
      ]));
      await _launchSeeded(tester, overrides: [_clock(hour)]);

      expect(find.text(SS1.cook), findsOneWidget);
      // Tonal: no filled primary button on a screen with a plan.
      expect(find.byType(FilledButton), findsOneWidget);
      final recipeTitle =
          _seed!.recipesById[hour == 7 ? 'oatmeal_apple' : 'borscht']!.title;
      expect(recipeTitle, startsWith(title));
      expect(_cookIn(recipeTitle), findsOneWidget);
    });
  }

  testWidgets('far from the priced city the header says whose prices they are', (tester) async {
    SharedPreferences.setMockInitialValues(_prefs([_entry(14, MealType.lunch, 'borscht')]));
    await _launchSeeded(tester, overrides: [pricesApproximateProvider.overrideWithValue(true)]);
    expect(find.text('середа, 14 жовтня · ціни: Київ'), findsOneWidget);
  });

  testWidgets('empty day in a planned week: phrase and empty stops', (tester) async {
    SharedPreferences.setMockInitialValues(_prefs([_entry(16, MealType.dinner, 'borscht')]));
    await _launchSeeded(tester);

    expect(find.text(SS1.nothingToday), findsOneWidget);
    expect(find.text(SS1.addBreakfast), findsOneWidget);
    expect(find.text(SS1.addLunch), findsOneWidget);
    expect(find.text(SS1.addDinner), findsOneWidget);
    expect(find.text(SS1.cook), findsNothing);
    expect(find.text(SS1.emptyWeekTitle), findsNothing);
    expect(find.textContaining('Купити на сьогодні'), findsNothing);
    // No dishes today: no hero with a zero sum, no calories in the week line.
    expect(find.text(SS1.heroLabel), findsNothing);
    expect(find.text('0,00 грн'), findsNothing);
    expect(find.textContaining('Калорії'), findsNothing);
    expect(find.textContaining(RegExp('^Тиждень:')), findsOneWidget);
  });

  testWidgets('rows: no budget yet, tap opens the budget', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': encodePlan([_entry(14, MealType.breakfast, 'oatmeal_apple')]),
    });
    await _launchSeeded(tester);

    await tester.tap(find.text(SS1.setBudget));
    await _settle(tester);
    expect(find.byType(TodayScreen), findsNothing);
  });

  testWidgets('rows over a limit say by how much', (tester) async {
    SharedPreferences.setMockInitialValues({
      // Four times 748 kcal: 2 993 of 2 000.
      'meal_plan_v1': encodePlan([
        for (final meal in MealType.values) _entry(14, meal, 'oatmeal_apple'),
      ]),
      'budget_week_kopecks': 100, // 1 UAH
    });
    await _launchSeeded(tester);

    final container = ProviderScope.containerOf(tester.element(find.byType(TodayScreen)));
    final week = container.read(periodSummaryForProvider(DateRange.week(_today)))!;
    final over = formatUah(
      week.purchaseTotal - const Money(100),
      withKopecks: false,
      withCurrency: false,
    );
    expect(find.text(SS1.budgetOver(over)), findsOneWidget);
    expect(find.textContaining(RegExp(r'^на .* ккал більше$')), findsOneWidget);
  });

  testWidgets('calories row without a family opens the goal dialog', (tester) async {
    await _launchSeeded(tester);

    await tester.tap(find.textContaining('Калорії'));
    await _settle(tester);
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text(S.kcalGoal), findsOneWidget);
    expect(find.byType(FamilyScreen), findsNothing);
  });

  testWidgets('calories row with a family opens the family', (tester) async {
    SharedPreferences.setMockInitialValues({
      ..._prefs([_entry(14, MealType.breakfast, 'oatmeal_apple')]),
      'family_v1': '[{"id":"1","type":"adult","percent":100,"kcal":2000}]',
    });
    await _launchSeeded(tester);

    await tester.tap(find.textContaining('Калорії'));
    await _settle(tester);
    expect(find.byType(FamilyScreen), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgets('week row opens the budget', (tester) async {
    await _launchSeeded(tester);

    await tester.tap(find.textContaining('Тиждень:'));
    await _settle(tester);
    expect(find.byType(BudgetScreen), findsOneWidget);
  });

  testWidgets('empty week invites to build it and opens the sheet', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await _launchSeeded(tester);

    expect(find.text(SS1.emptyWeekTitle), findsOneWidget);
    expect(find.text(SS1.schedule), findsNothing);
    expect(find.text(SS1.heroLabel), findsNothing);
    await tester.tap(find.byKey(const ValueKey('teaser_auto_plan')));
    await _settle(tester);
    expect(find.byKey(const ValueKey('auto_plan_accept')), findsOneWidget);
  });

  testWidgets('address row: "later" hides it for good', (tester) async {
    final enabled = [locationPromptEnabledProvider.overrideWithValue(true)];
    await _launchSeeded(tester, overrides: enabled);

    expect(find.text(SS1.addressRow), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.tap(find.byTooltip(SS1.later));
    await _settle(tester);
    expect(find.text(SS1.addressRow), findsNothing);
    final prefs = (await tester.runAsync(SharedPreferences.getInstance))!;
    expect(prefs.getBool('location_prompt_seen_v1'), isTrue);

    // A new app with the same storage: the row does not come back.
    await tester.pumpWidget(const SizedBox.shrink());
    await _launchSeeded(tester, overrides: enabled);
    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.text(SS1.addressRow), findsNothing);
  });

  testWidgets('address row: absent when the place is set', (tester) async {
    SharedPreferences.setMockInitialValues({
      ..._prefs([_entry(14, MealType.breakfast, 'oatmeal_apple')]),
      'user_location_v1': jsonEncode(const UserLocation(
        point: GeoPoint(50.45, 30.52),
        label: 'вул. Хрещатик, 1',
        source: LocationSource.address,
      ).toJson()),
    });
    await _launchSeeded(
      tester,
      overrides: [locationPromptEnabledProvider.overrideWithValue(true)],
    );

    expect(find.byType(TodayScreen), findsOneWidget);
    expect(find.text(SS1.addressRow), findsNothing);
  });

  testWidgets('catalog error shows the error state', (tester) async {
    await _launchSeeded(tester, overrides: [
      // An Error is not retried by Riverpod, so no timer is left behind.
      seedDataProvider.overrideWith((ref) => throw StateError('catalog')),
    ]);

    expect(find.byType(ErrorState), findsOneWidget);
    expect(find.text(SS1.heroLabel), findsNothing);
  });

  testWidgets('loading shows skeletons', (tester) async {
    await _surface(tester, const Size(420, 1000));
    final never = Completer<SeedData>();
    await tester.pumpWidget(ProviderScope(
      overrides: [..._base(), seedDataProvider.overrideWith((ref) => never.future)],
      child: const OrarioApp(),
    ));
    await tester.pump(const Duration(milliseconds: 500));

    expect(find.byType(Skeleton), findsWidgets);
    expect(find.text(SS1.heroLabel), findsNothing);
  });

  for (final (name, plan) in [
    (
      'planned day',
      [
        _entry(14, MealType.breakfast, 'oatmeal_apple'),
        _entry(14, MealType.dinner, 'borscht'),
      ]
    ),
    ('empty week', <PlanEntry>[]),
  ]) {
    testWidgets('no overflow at width 320 and text scale 2.0: $name', (tester) async {
      SharedPreferences.setMockInitialValues(_prefs(plan));
      await _surface(tester, const Size(320, 640));
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      _seed ??= (await tester.runAsync(loadShotSeed))!;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ..._base(),
          baseSeedProvider.overrideWith((ref) => _seed!),
          locationPromptEnabledProvider.overrideWithValue(true),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          locale: const Locale('uk'),
          supportedLocales: const [Locale('uk')],
          localizationsDelegates: const [
            GlobalMaterialLocalizations.delegate,
            GlobalWidgetsLocalizations.delegate,
            GlobalCupertinoLocalizations.delegate,
          ],
          home: const TodayScreen(),
        ),
      ));
      await _settle(tester);
      expect(tester.takeException(), isNull);

      for (var i = 0; i < 20; i++) {
        await tester.drag(find.byType(CustomScrollView).first, const Offset(0, -300));
        await tester.pump(const Duration(milliseconds: 500));
        expect(tester.takeException(), isNull);
      }
      // The bottom of the page was reached.
      expect(find.byTooltip(SS1.later), findsOneWidget);
    });
  }
}
