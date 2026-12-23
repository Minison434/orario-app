import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/shopping/data/store_providers.dart';
import 'package:my_app/features/shopping/domain/store_options.dart';
import 'package:my_app/features/shopping/presentation/store_options_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fixtures.dart';

final kg = Quantity.of(1, Unit.kg);

Price at(
  String storeId,
  String ingredient,
  Money money,
  Quantity pack, {
  String city = kyiv,
  bool demo = false,
  String? url,
}) =>
    Price(
      ingredientId: ingredient,
      storeId: storeId,
      cityId: city,
      price: money,
      packSize: pack,
      observedAt: observed,
      sourceType: demo ? PriceSourceType.manualCsv : PriceSourceType.siteCollection,
      sourceRef: demo ? 'демо' : storeId.split('_').first,
      confidence: demo ? Confidence.demo : Confidence.medium,
      productName: demo ? null : 'Товар $ingredient',
      sourceUrl: demo ? null : (url ?? 'https://shop.example/product/$ingredient'),
    );

// Borscht x4 needs beet, onion and oil (whole packs).
final demoPrices = [
  at('demo_kyiv', 'beet', const Money.uah(50), kg, demo: true),
  at('demo_kyiv', 'onion', const Money.uah(50), kg, demo: true),
  at('demo_kyiv', 'oil', const Money.uah(50), Quantity.of(1, Unit.l), demo: true),
  at('demo_lviv', 'beet', const Money.uah(40), kg, city: 'lviv', demo: true),
  at('demo_lviv', 'onion', const Money.uah(40), kg, city: 'lviv', demo: true),
  at('demo_lviv', 'oil', const Money.uah(40), Quantity.of(1, Unit.l), city: 'lviv', demo: true),
];

// Chain "alpha": all three ingredients, cheaper. Chain "beta": no oil.
final alphaPrices = [
  at('alpha_kyiv', 'beet', const Money.uah(20), kg),
  at('alpha_kyiv', 'onion', const Money.uah(15), kg),
  at('alpha_kyiv', 'oil', const Money.uah(70), Quantity.of(1, Unit.l)),
];
final betaPrices = [
  at('beta_kyiv', 'beet', const Money.uah(10), kg),
  at('beta_kyiv', 'onion', const Money.uah(10), kg),
];

List<StoreOption> options(List<Price> prices, {String city = kyiv}) =>
    buildStoreOptions(
      plan: plan([entry('borscht', 4)]),
      range: DateRange.week(DateTime.utc(2026, 10, 14)),
      cityId: city,
      prices: prices,
      ingredients: ingredients,
      recipes: recipes,
    );

void main() {
  group('helpers', () {
    test('chainOf takes the part of the store id before the first underscore', () {
      expect(chainOf(at('silpo_kyiv', 'beet', Money.zero, kg)), 'silpo');
      expect(chainOf(at('demo_lviv', 'beet', Money.zero, kg, demo: true)), 'demo');
      expect(chainOf(at('plain', 'beet', Money.zero, kg)), 'plain');
    });

    test('realChains lists chains without demo, sorted', () {
      expect(realChains([...demoPrices, ...betaPrices, ...alphaPrices]), ['alpha', 'beta']);
      expect(realChains(demoPrices), isEmpty);
    });

    test('pricesOfChain adds demo prices only for what the chain lacks', () {
      final all = [...demoPrices, ...betaPrices].where((p) => p.cityId == kyiv).toList();
      final beta = pricesOfChain(all, 'beta');
      final byIngredient = {for (final p in beta) p.ingredientId: p};
      expect(byIngredient['beet']!.storeId, 'beta_kyiv');
      expect(byIngredient['onion']!.storeId, 'beta_kyiv');
      expect(byIngredient['oil']!.storeId, 'demo_kyiv'); // beta has no oil
      expect(beta.length, 3);
      expect(pricesOfChain(all, 'demo').every((p) => chainOf(p) == 'demo'), isTrue);
    });
  });

  group('buildStoreOptions', () {
    test('only demo prices give a single demo option', () {
      final o = options(demoPrices);
      expect(o, hasLength(1));
      expect(o.single.isDemo, isTrue);
      expect(o.single.demoItems, 0);
      expect(o.single.total, const Money.uah(150)); // 3 packs x 50
      expect(o.single.linkedItems, isEmpty);
    });

    test('one option per chain with its own totals', () {
      final o = options([...demoPrices, ...alphaPrices, ...betaPrices]);
      expect(o.map((x) => x.chainId), ['alpha', 'beta']);
      final alpha = o.first;
      expect(alpha.total, const Money.uah(20 + 15 + 70));
      expect(alpha.demoItems, 0);
      expect(alpha.ownItems, 3);
      final beta = o.last;
      // beet 10 + onion 10 + oil from the demo fallback 50
      expect(beta.total, const Money.uah(70));
      expect(beta.demoItems, 1);
      expect(beta.ownItems, 2);
    });

    test('a line without a price is not an own price', () {
      // Borscht needs oil, and nobody has a price for it here.
      final alpha = options(alphaPrices.where((p) => p.ingredientId != 'oil').toList()).single;
      expect(alpha.itemCount, 3);
      expect(alpha.demoItems, 0);
      expect(alpha.ownItems, 2);
    });

    test('fewer demo-priced items come before a lower total', () {
      final o = options([...demoPrices, ...alphaPrices, ...betaPrices]);
      expect(o.first.chainId, 'alpha'); // 105 with no demo beats 70 with demo
      expect(o.first.total.kopecks > o.last.total.kopecks, isTrue);
    });

    test('with equal coverage the cheaper chain comes first', () {
      final cheap = [
        at('cheap_kyiv', 'beet', const Money.uah(5), kg),
        at('cheap_kyiv', 'onion', const Money.uah(5), kg),
        at('cheap_kyiv', 'oil', const Money.uah(5), Quantity.of(1, Unit.l)),
      ];
      final o = options([...demoPrices, ...alphaPrices, ...cheap]);
      expect(o.map((x) => x.chainId), ['cheap', 'alpha']);
    });

    test('prices of another city are ignored', () {
      final o = options([...demoPrices, ...alphaPrices], city: 'lviv');
      expect(o, hasLength(1));
      expect(o.single.isDemo, isTrue);
      expect(o.single.total, const Money.uah(120)); // Lviv demo 3 x 40
    });

    test('linked items carry product names and pages for "open in store"', () {
      final alpha = options([...demoPrices, ...alphaPrices]).first;
      expect(alpha.linkedItems, hasLength(3));
      expect(alpha.linkedItems.first.price!.sourceUrl, startsWith('https://shop.example/'));
      // Items priced from the demo fallback have no page.
      final beta = options([...demoPrices, ...betaPrices]).first;
      expect(beta.linkedItems, hasLength(2));
    });

    test('empty plan gives options with empty lists', () {
      final o = buildStoreOptions(
        plan: plan([]),
        range: DateRange.week(DateTime.utc(2026, 10, 14)),
        cityId: kyiv,
        prices: [...demoPrices, ...alphaPrices],
        ingredients: ingredients,
        recipes: recipes,
      );
      expect(o.single.chainId, 'alpha');
      expect(o.single.itemCount, 0);
      expect(o.single.total, Money.zero);
    });
  });

  group('names and text', () {
    test('chain names are plain text, demo is labelled', () {
      expect(chainName('silpo'), 'Сільпо');
      expect(chainName('fora'), 'Фора');
      expect(chainName('demo'), 'Орієнтовні демо-ціни');
      expect(chainName('other'), 'other');
    });

    test('list text has a product per line with amount, price and page', () {
      final alpha = options([...demoPrices, ...alphaPrices]).first;
      final text = OpenInStoreSheet.listText(alpha);
      expect(text, contains('1. Товар '));
      expect(text, contains('1 × 1 кг'));
      expect(text, contains('https://shop.example/product/'));
      expect(text.split('\n').length, alpha.linkedItems.length * 2);
    });
  });

  group('selected chain', () {
    test('is saved on the device and can be cleared', () async {
      SharedPreferences.setMockInitialValues({});
      final c = ProviderContainer();
      addTearDown(c.dispose);
      expect(await c.read(selectedChainProvider.future), isNull);
      await c.read(selectedChainProvider.notifier).select('fora');
      expect(c.read(selectedChainProvider).value, 'fora');
      expect((await SharedPreferences.getInstance()).getString('selected_chain_v1'), 'fora');
      await c.read(selectedChainProvider.notifier).select(null);
      expect(c.read(selectedChainProvider).value, isNull);

      SharedPreferences.setMockInitialValues({'selected_chain_v1': 'silpo'});
      final again = ProviderContainer();
      addTearDown(again.dispose);
      expect(await again.read(selectedChainProvider.future), 'silpo');
    });
  });
}
