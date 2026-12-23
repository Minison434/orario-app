import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/shopping/data/shopping_period.dart';
import 'package:my_app/features/shopping/data/store_providers.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/domain/store_options.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/fixtures.dart';

Price _p(String ingredient, String store) => price(
      ingredient,
      const Money(10000),
      Quantity.of(100, Unit.g),
      store: store,
    );

StoreOption _option(String chain, {required int items}) => StoreOption(
      chainId: chain,
      cityId: kyiv,
      list: ShoppingList(items: [
        for (var i = 0; i < items; i++)
          ShoppingItem(
            ingredientId: 'i$i',
            name: 'Продукт $i',
            aisle: Aisle.grocery,
            needed: Quantity.of(100, Unit.g),
            issue: ShoppingIssue.noPrice,
          ),
      ]),
      demoItems: 0,
    );

void main() {
  group('chain order and default chain (E9)', () {
    test('compareChains follows chainOrder, unknown chains last, alphabetical', () {
      expect(compareChains('silpo', 'fora'), lessThan(0));
      expect(compareChains('atb', 'novus'), greaterThan(0));
      expect(compareChains('zeta', 'alpha'), greaterThan(0));
      expect(compareChains('atb', 'zeta'), lessThan(0));
    });

    test('empty plan: the chain with most ingredients wins', () {
      final chain = defaultChain(
        weekOptions: const [],
        cityPrices: [
          _p('beet', 'silpo_kyiv'),
          _p('onion', 'silpo_kyiv'),
          _p('beet', 'fora_kyiv'),
        ],
      );
      expect(chain, 'silpo');
    });

    test('empty plan, tie: the nearer chain wins', () {
      final prices = [_p('beet', 'silpo_kyiv'), _p('beet', 'fora_kyiv')];
      expect(
        defaultChain(weekOptions: const [], cityPrices: prices, distances: {'silpo': 900, 'fora': 300}),
        'fora',
      );
    });

    test('empty plan, tie without distances: chainOrder wins', () {
      final prices = [_p('beet', 'fora_kyiv'), _p('beet', 'silpo_kyiv')];
      expect(defaultChain(weekOptions: const [], cityPrices: prices), 'silpo');
    });

    test('no real chains gives the demo chain', () {
      expect(defaultChain(weekOptions: const [], cityPrices: const []), demoChain);
    });

    test('non-empty plan: the first week option wins', () {
      final chain = defaultChain(
        weekOptions: [_option('atb', items: 2), _option('silpo', items: 2)],
        cityPrices: [_p('beet', 'silpo_kyiv'), _p('onion', 'silpo_kyiv')],
      );
      expect(chain, 'atb');
    });
  });

  group('active chain', () {
    test('chosen chain from prefs is kept', () async {
      SharedPreferences.setMockInitialValues({'selected_chain_v1': 'fora'});
      final c = ProviderContainer(overrides: [
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 19)),
      ]);
      addTearDown(c.dispose);
      expect(await c.read(selectedChainProvider.future), 'fora');
    });
  });

  group('shopping period range', () {
    // 2026-10-14 is a Wednesday.
    final today = DateTime.utc(2026, 10, 14);

    ProviderContainer container() {
      final c = ProviderContainer(overrides: [
        todayProvider.overrideWithValue(today),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    void expectRange(DateRange r, DateTime start, DateTime end) {
      expect(r.start, start);
      expect(r.end, end);
    }

    test('week is the default; each period has its own range', () {
      final c = container();
      expect(c.read(shoppingPeriodProvider), ShoppingPeriod.week);
      expectRange(c.read(shoppingRangeProvider), DateTime.utc(2026, 10, 12), DateTime.utc(2026, 10, 18));

      c.read(shoppingPeriodProvider.notifier).select(ShoppingPeriod.today);
      expectRange(c.read(shoppingRangeProvider), DateTime.utc(2026, 10, 14), DateTime.utc(2026, 10, 14));

      c.read(shoppingPeriodProvider.notifier).select(ShoppingPeriod.nextWeek);
      expectRange(c.read(shoppingRangeProvider), DateTime.utc(2026, 10, 19), DateTime.utc(2026, 10, 25));

      c.read(shoppingPeriodProvider.notifier).select(ShoppingPeriod.month);
      expectRange(c.read(shoppingRangeProvider), DateTime.utc(2026, 10, 1), DateTime.utc(2026, 10, 31));
    });

    test('shopping period does not change the planner view', () {
      final c = container();
      final before = c.read(plannerViewProvider).range.start;
      c.read(shoppingPeriodProvider.notifier).select(ShoppingPeriod.month);
      expect(c.read(plannerViewProvider).range.start, before);
    });
  });
}
