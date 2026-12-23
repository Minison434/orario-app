import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/budget/data/budget_providers.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/backup/data/backup_service.dart';
import 'package:my_app/features/planner/data/auto_plan_provider.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/period_summary.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/shopping/data/pantry_provider.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';
import 'package:my_app/features/shopping/data/widget_snapshot.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';
import 'package:my_app/features/shopping/presentation/shopping_text.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/fixtures.dart';

/// 2 servings: 600 g beet and 10 g salt.
final _soup = Recipe(
  id: 'soup',
  title: 'Юшка',
  servings: 2,
  minutes: 30,
  ingredients: [
    RecipeIngredient(ingredientId: 'beet', quantity: Quantity.of(600, Unit.g)),
    RecipeIngredient(ingredientId: 'salt', quantity: Quantity.of(10, Unit.g)),
  ],
  steps: const ['Зварити.'],
);

final _book = PriceBook([
  price('beet', Money.uah(20), Quantity.of(1, Unit.kg)),
  price('salt', Money.uah(15), Quantity.of(1, Unit.kg)),
]);

ShoppingListBuilder _builder({Set<String> pantry = const {}, PriceBook? book}) => ShoppingListBuilder(
      priceBook: book ?? _book,
      ingredients: ingredients,
      recipes: {_soup.id: _soup},
      pantry: pantry,
    );

final _week = DateRange.week(DateTime.utc(2026, 10, 12));
final _plan = plan([entry('soup', 2)]);

PeriodSummary _summary(Set<String> pantry, {PriceBook? book}) => summarizePeriod(
      plan: _plan,
      range: _week,
      recipes: {_soup.id: _soup},
      calculator: CostCalculator(priceBook: book ?? _book, ingredients: ingredients),
      shoppingBuilder: _builder(pantry: pantry, book: book),
      cityId: kyiv,
    );

ProviderContainer _container() {
  final c = ProviderContainer(overrides: [
    appConfigProvider.overrideWithValue(
      const AppConfig(flavor: Flavor.dev, priceSource: PriceSourceType.siteCollection),
    ),
    todayProvider.overrideWithValue(DateTime.utc(2026, 10, 12)),
  ]);
  addTearDown(c.dispose);
  return c;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('pantry products are not bought and are listed apart', () {
    final all = _builder().build(_plan, cityId: kyiv);
    expect(all.items.map((i) => i.ingredientId), ['beet', 'salt']);
    expect(all.atHome, isEmpty);
    expect(all.purchaseTotal, Money.uah(35));

    final list = _builder(pantry: {'salt'}).build(_plan, cityId: kyiv);
    expect(list.items.map((i) => i.ingredientId), ['beet']);
    expect(list.purchaseTotal, Money.uah(20));
    final salt = list.atHome.single;
    expect(salt.needed, all.items.last.needed);
    expect(salt.name, 'Сіль');
    expect([salt.price, salt.packs, salt.cost], everyElement(isNull));
  });

  test('dish cost keeps the pantry, leftovers are not reduced by it', () {
    final without = _summary(const {});
    final with_ = _summary({'salt'});
    expect(with_.dishCostTotal, without.dishCostTotal);
    expect(with_.dishCostByDay, without.dishCostByDay);
    // Dish: 12.00 beet + 0.15 salt, counted as shown (whole hryvnias); bought:
    // one 20.00 pack of beet.
    expect(with_.dishCostTotal, Money.uah(12));
    expect(with_.pantryUsedCost, const Money(15));
    expect(with_.purchaseTotal, Money.uah(20));
    // From the shown sum, so that dishes + leftovers = purchase in the receipt.
    expect(with_.leftoverValue, const Money(2000 - (1200 - 15)));
    expect(without.leftoverValue, const Money(3500 - 1200));
  });

  test('a pantry product without a price does not make the sum incomplete', () {
    final book = PriceBook([price('beet', Money.uah(20), Quantity.of(1, Unit.kg))]);
    expect(_summary(const {}, book: book).hasMissingPrices, isTrue);
    expect(_summary({'salt'}, book: book).hasMissingPrices, isFalse);
  });

  test('no stored value gives the default set; an emptied one stays empty', () async {
    final first = _container();
    expect(await first.read(pantryProvider.future), defaultPantry);
    final notifier = first.read(pantryProvider.notifier);
    await Future.wait([for (final id in defaultPantry) notifier.remove(id)]);
    expect((await SharedPreferences.getInstance()).getString('pantry_v1'), '[]');

    final second = _container();
    expect(await second.read(pantryProvider.future), isEmpty);
    await second.read(pantryProvider.notifier).add('salt');
    expect(await _container().read(pantryProvider.future), {'salt'});
  });

  test('the auto plan counts the same purchase as the shopping list', () async {
    SharedPreferences.setMockInitialValues({'selected_chain_v1': 'silpo'});
    final c = _container();
    await c.read(seedDataProvider.future);
    await c.read(mealPlanProvider.future);
    await c.read(pantryProvider.future);
    await c.read(budgetProvider.future);
    c.listen(autoPlanProvider(0), (_, _) {});
    final result = c.read(autoPlanProvider(0)).result!;
    await c.read(mealPlanProvider.notifier).addAll(result.entries);

    final list = c.read(shoppingListProvider)!;
    expect(list.atHome, isNotEmpty);
    expect(list.items.where((i) => defaultPantry.contains(i.ingredientId)), isEmpty);
    expect(result.purchaseTotal, list.purchaseTotal);
  });

  test('the first shopping list while the pantry loads uses the stored pantry', () async {
    SharedPreferences.setMockInitialValues({'selected_chain_v1': 'silpo'});
    final a = _container();
    await a.read(seedDataProvider.future);
    await a.read(mealPlanProvider.future);
    await a.read(pantryProvider.future);
    await a.read(budgetProvider.future);
    a.listen(autoPlanProvider(0), (_, _) {});
    final result = a.read(autoPlanProvider(0)).result!;
    await a.read(mealPlanProvider.notifier).addAll(result.entries);
    for (final id in defaultPantry) {
      await a.read(pantryProvider.notifier).remove(id);
    }
    expect((await SharedPreferences.getInstance()).getString('pantry_v1'), '[]');

    final b = _container();
    await b.read(seedDataProvider.future);
    await b.read(mealPlanProvider.future);
    expect(b.read(shoppingListProvider), isNull);
    await b.read(pantryProvider.future);
    final first = b.read(shoppingListProvider);
    expect(first, isNotNull);
    expect(first!.atHome, isEmpty);
    expect(first.items.map((i) => i.ingredientId), contains('salt'));
  });

  test('widget snapshot and share text leave the pantry out', () {
    final list = _builder(pantry: {'salt'}).build(_plan, cityId: kyiv);
    final snapshot = jsonDecode(buildWidgetSnapshot(
      uid: '',
      group: '',
      range: _week,
      list: list,
      marks: const {},
      extras: const [],
    )) as Map<String, dynamic>;
    expect(snapshot['total'], 1);
    expect(jsonEncode(snapshot), isNot(contains('Сіль')));
    final text = shoppingListText(list: list, range: _week, checked: const {}, title: 'Список')!;
    expect(text, contains('Буряк'));
    expect(text, isNot(contains('Сіль')));
  });

  test('backup and restore keep the pantry, an empty one too', () async {
    for (final stored in ['["salt","oats"]', '[]']) {
      SharedPreferences.setMockInitialValues({'pantry_v1': stored});
      final file = await const BackupService().create();
      SharedPreferences.setMockInitialValues({});
      await const BackupService().restore(file);
      expect(await _container().read(pantryProvider.future), (jsonDecode(stored) as List).toSet());
    }
  });
}
