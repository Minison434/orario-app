import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s4.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/planner/presentation/add_to_plan_sheet.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/domain/storage.dart';
import 'package:my_app/features/recipes/presentation/recipe_detail_screen.dart';
import 'package:my_app/features/shopping/data/extra_items_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _beet = Ingredient(
  id: 'beet',
  name: 'Буряк',
  aisle: Aisle.produce,
  kcalPer100g: 43,
  proteinPer100g: 1.6,
  fatPer100g: 0.2,
  carbsPer100g: 9.6,
);

/// No energy data, so the calories of a dish with it are a lower bound.
const _salt = Ingredient(id: 'salt', name: 'Сіль', aisle: Aisle.grocery);

/// A product of one's own: not in the bundled data.
const _custom = Ingredient(id: 'custom', name: 'Мій соус', aisle: Aisle.other, allergensKnown: false);

Recipe _recipe({bool own = false}) => Recipe(
      id: 'borscht',
      title: 'Борщ український зі сметаною та пампушками',
      servings: 4,
      minutes: 60,
      isOwn: own,
      categories: const [RecipeCategory.soups],
      storage: const Storage(fridgeDays: 3, freezerDays: 90),
      ingredients: [
        RecipeIngredient(ingredientId: 'beet', quantity: Quantity.of(400, Unit.g)),
        RecipeIngredient(ingredientId: own ? 'custom' : 'salt', quantity: Quantity.of(10, Unit.g)),
      ],
      steps: const ['Наріжте буряк.', 'Зваріть.'],
    );

final _beetPrice = Price(
  ingredientId: 'beet',
  storeId: 's',
  cityId: cities.first.id,
  price: const Money.uah(20),
  packSize: Quantity.of(1, Unit.kg),
  observedAt: DateTime(2026, 10, 18),
  sourceType: PriceSourceType.manualCsv,
  sourceRef: 'демо',
  confidence: Confidence.demo,
);

Future<void> _pump(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump(const Duration(milliseconds: 400));
  }
}

Future<void> _open(
  WidgetTester tester, {
  Recipe? recipe,
  String recipeId = 'borscht',
  bool priced = true,
  Size size = const Size(420, 900),
  double textScale = 1,
  Future<SeedData>? seed,
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  final prices = priced ? [_beetPrice] : <Price>[];
  final data = SeedData(
    ingredients: const {'beet': _beet, 'salt': _salt, 'custom': _custom},
    recipes: [recipe ?? _recipe()],
    prices: prices,
  );
  final base = SeedData(ingredients: const {'beet': _beet, 'salt': _salt}, recipes: const [], prices: prices);

  await tester.pumpWidget(ProviderScope(
    overrides: [
      seedDataProvider.overrideWith((ref) => seed ?? Future.value(data)),
      baseSeedProvider.overrideWith((ref) async => base),
      priceBookProvider.overrideWithValue(PriceBook(prices)),
      selectedCityProvider.overrideWithValue(cities.first),
      pricesApproximateProvider.overrideWithValue(false),
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(textScale)),
        child: child!,
      ),
      home: RecipeDetailScreen(recipeId: recipeId),
    ),
  ));
}

/// Scrolls to the middle of the screen (the top is under the app bar) and taps.
Future<void> _tap(WidgetTester tester, Finder finder) async {
  await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
  await tester.pump();
  await tester.tap(finder);
  await _pump(tester);
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('details are collapsed by default and open on a tap', (tester) async {
    await _open(tester);
    await _pump(tester);

    expect(find.text(SS4.per100g), findsNothing);
    expect(find.textContaining('8,00 грн'), findsNothing);
    expect(find.text(S.prepNote), findsNothing);

    await _tap(tester, find.byKey(const ValueKey('price_details')));
    expect(find.textContaining('8,00 грн'), findsWidgets);

    await _tap(tester, find.byKey(const ValueKey('nutrition_details')));
    expect(find.text(SS4.per100g), findsOneWidget);
  });

  testWidgets('incomplete nutrition is shown as a lower bound', (tester) async {
    await _open(tester);
    await _pump(tester);

    expect(find.textContaining('від '), findsWidgets);
  });

  testWidgets('a missing recipe says so', (tester) async {
    await _open(tester, recipeId: 'gone');
    await _pump(tester);

    expect(find.text(SS4.gone), findsOneWidget);
  });

  testWidgets('loading shows skeletons', (tester) async {
    await _open(tester, seed: Completer<SeedData>().future);
    await tester.pump();

    expect(find.byType(Skeleton), findsWidgets);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('ingredients go to the shopping list once, undo removes them', (tester) async {
    await _open(tester);
    await _pump(tester);
    final container = ProviderScope.containerOf(tester.element(find.byType(RecipeDetailScreen)));
    int count() => container.read(extraItemsProvider).value?.length ?? 0;

    await _tap(tester, find.text(SS4.toShopping));
    expect(count(), 2);
    await tester.tap(find.text(SS4.undo));
    await _pump(tester);
    expect(count(), 0);

    await _tap(tester, find.text(SS4.toShopping));
    expect(count(), 2);
    await _tap(tester, find.text(SS4.toShopping));
    expect(count(), 2);
    expect(find.text(SS4.alreadyInShopping), findsOneWidget);
  });

  testWidgets('own product: allergens are said to be unchecked', (tester) async {
    await _open(tester, recipe: _recipe(own: true));
    await _pump(tester);

    expect(find.text(SS4.allergensUnchecked), findsOneWidget);
  });

  testWidgets('no family: "У план" without touching the stepper starts the sheet at one portion', (tester) async {
    // The recipe has 4 servings, but with no family the plan gets one portion.
    await _open(tester);
    await _pump(tester);

    await tester.tap(find.text(SS4.toPlan));
    await _pump(tester);

    final stepper = find.descendant(of: find.byType(AddToPlanSheet), matching: find.byType(QtyStepper));
    expect(stepper, findsOneWidget);
    expect(tester.widget<QtyStepper>(stepper).value, 1);
  });

  testWidgets('no prices: said so, not zero', (tester) async {
    await _open(tester, priced: false);
    await _pump(tester);

    expect(find.text(SCommon.noPrice), findsOneWidget);
    expect(find.textContaining('0,00'), findsNothing);
  });

  testWidgets('a narrow screen with large text does not overflow', (tester) async {
    SharedPreferences.setMockInitialValues({
      'family_v1': encodeFamily([
        FamilyMember.of('a', MemberType.adult, name: 'Олександра'),
        FamilyMember.of('b', MemberType.child, name: 'Соломія'),
      ]),
    });
    await _open(tester, size: const Size(320, 800), textScale: 2);
    await _pump(tester);
    expect(tester.takeException(), isNull);

    await _tap(tester, find.byKey(const ValueKey('price_details')));
    await _tap(tester, find.byKey(const ValueKey('nutrition_details')));
    await _tap(tester, find.text(SS4.per100g));
    await _tap(tester, find.textContaining(S.prepTitle));
    expect(tester.takeException(), isNull);
  });
}
