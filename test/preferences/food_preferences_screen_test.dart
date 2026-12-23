import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s9b.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/preferences/data/preferences_providers.dart';
import 'package:my_app/features/preferences/domain/food_preferences.dart';
import 'package:my_app/features/preferences/presentation/food_preferences_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late ProviderContainer container;

  Future<void> open(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    container = ProviderContainer();
    addTearDown(container.dispose);
    await container.read(foodPreferencesProvider.future);
    tester.view.physicalSize = const Size(900, 3200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container,
      child: const MaterialApp(home: FoodPreferencesScreen()),
    ));
    await tester.pumpAndSettle();
  }

  FoodPreferences saved() => container.read(foodPreferencesValueProvider);

  Future<void> unfold(WidgetTester tester, String title) async {
    await tester.tap(find.textContaining(title));
    await tester.pumpAndSettle();
  }

  testWidgets('shows the sections and the defaults', (tester) async {
    await open(tester);
    expect(find.text(S.foodGoalTitle), findsOneWidget);
    expect(find.text(SS9b.allergensLine(SS9b.noAllergens)), findsOneWidget);
    expect(find.text(SS9b.equipmentLine(SS9b.allEquipmentOn)), findsOneWidget);
    expect(find.text(S.allergenGluten), findsNothing);
    await unfold(tester, SS9b.allergensLine(''));
    await unfold(tester, SS9b.equipmentLine(''));
    expect(find.text(S.allergenGluten), findsOneWidget);
    expect(find.text(S.equipmentOven), findsOneWidget);
    expect(find.text(S.foodStove), findsOneWidget);
  });

  testWidgets('choosing a goal is saved', (tester) async {
    await open(tester);
    await tester.tap(find.byKey(const ValueKey('goal_lose')));
    await tester.pumpAndSettle();
    expect(saved().goal, DietGoal.lose);
  });

  testWidgets('meals and snacks are saved', (tester) async {
    await open(tester);
    await tester.tap(find.text(S.foodMealsTwo));
    await tester.pumpAndSettle();
    expect(saved().mainMeals, 2);
    await tester.tap(find.byKey(const ValueKey('snacks')));
    await tester.pumpAndSettle();
    expect(saved().snacks, isTrue);
  });

  testWidgets('allergens are ticked on and off', (tester) async {
    await open(tester);
    await unfold(tester, SS9b.allergensLine(''));
    await tester.tap(find.byKey(const ValueKey('allergen_gluten')));
    await tester.pumpAndSettle();
    expect(saved().allergens, {Allergen.gluten});
    expect(find.text(SS9b.allergensLine(S.allergenGluten)), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('allergen_gluten')));
    await tester.pumpAndSettle();
    expect(saved().allergens, isEmpty);
  });

  testWidgets('equipment starts all on; unticking removes it', (tester) async {
    await open(tester);
    expect(saved().equipment, allEquipment);
    await unfold(tester, SS9b.equipmentLine(''));
    await tester.tap(find.byKey(const ValueKey('equipment_oven')));
    await tester.pumpAndSettle();
    expect(saved().equipment.contains(Equipment.oven), isFalse);
    expect(saved().equipment.length, allEquipment.length - 1);
  });

  testWidgets('reset brings the defaults back', (tester) async {
    await open(tester);
    await unfold(tester, SS9b.allergensLine(''));
    await tester.tap(find.byKey(const ValueKey('allergen_eggs')));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(S.foodPrefsReset));
    await tester.pumpAndSettle();
    expect(saved(), FoodPreferences.defaults);
  });

  testWidgets('says that the calorie goal is for adults and the elderly only', (tester) async {
    await open(tester);
    expect(find.text(SS9b.goalAdultsOnly), findsOneWidget);
    for (final g in DietGoal.values) {
      expect(find.byKey(ValueKey('goal_${g.name}')), findsOneWidget);
    }
    expect(find.byKey(const ValueKey('meals')), findsOneWidget);
    expect(find.byIcon(Icons.radio_button_checked_rounded), findsOneWidget);
  });

  Future<void> openWith(WidgetTester tester, FoodPreferencesNotifier Function() notifier) async {
    final c = ProviderContainer(
      retry: (_, _) => null,
      overrides: [foodPreferencesProvider.overrideWith(notifier)],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: FoodPreferencesScreen()),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('loading shows a skeleton', (tester) async {
    await openWith(tester, _Loading.new);
    expect(find.byType(SkeletonList), findsOneWidget);
  });

  testWidgets('a read error shows the defaults and says so', (tester) async {
    await openWith(tester, _Broken.new);
    expect(find.text(SS9b.readFailed), findsOneWidget);
    expect(find.text(S.foodGoalTitle), findsOneWidget);
  });

  testWidgets('narrow phone with huge text does not overflow', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: AppTheme.light(), home: const FoodPreferencesScreen()),
    ));
    await tester.pumpAndSettle();
    for (var i = 0; i < 20; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}

class _Loading extends FoodPreferencesNotifier {
  @override
  Future<FoodPreferences> build() => Future.any([]);
}

class _Broken extends FoodPreferencesNotifier {
  @override
  Future<FoodPreferences> build() async => throw StateError('broken');
}
