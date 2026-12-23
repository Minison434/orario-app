import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/prices/data/price_provider_factory.dart';
import 'package:my_app/core/money/money_format.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/core/units/quantity_format.dart';
import 'package:my_app/features/planner/domain/cost_calculator.dart';
import 'package:my_app/features/prices/data/demo_price_provider.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/data/seed_parser.dart';
import 'package:my_app/core/money/money.dart';

String _read(String name) => File('assets/seed/$name').readAsStringSync();

void main() {
  final ingredients = parseIngredients(_read('ingredients.json'));
  final recipes = parseRecipes(_read('recipes.json'));
  final prices = parseDemoPrices(_read('prices_demo.csv'), observedAt: DateTime(2026, 10, 18));
  final calc = CostCalculator(priceBook: PriceBook(prices), ingredients: ingredients);

  group('seed integrity', () {
    test('every recipe ingredient exists in the catalog', () {
      for (final r in recipes) {
        for (final line in r.ingredients) {
          expect(ingredients.containsKey(line.ingredientId), isTrue,
              reason: '${r.id}: ${line.ingredientId}');
          expect(line.quantity.milli, greaterThan(0), reason: r.id);
        }
      }
    });

    test('every catalog ingredient has a price in every city', () {
      for (final city in ['kyiv', 'lviv']) {
        for (final id in ingredients.keys) {
          final p = PriceBook(prices).cheapest(id, city);
          expect(p, isNotNull, reason: '$id in $city');
        }
      }
    });

    test('prices are demo, positive and marked as manual_csv', () {
      for (final p in prices) {
        expect(p.confidence, Confidence.demo);
        expect(p.sourceType, PriceSourceType.manualCsv);
        expect(p.sourceRef, 'демо');
        expect(p.price.kopecks, greaterThan(0));
        expect(p.packSize.milli, greaterThan(0));
      }
    });

    test('every recipe is fully priced in both cities (units compatible)', () {
      for (final city in ['kyiv', 'lviv']) {
        for (final r in recipes) {
          final cost = calc.dishCost(r, portions: r.servings, cityId: city);
          expect(cost.isComplete, isTrue,
              reason: '${r.id} in $city missing ${cost.missingIngredientIds}');
          expect(cost.perServing.kopecks, greaterThan(0), reason: r.id);
        }
      }
    });

    test('per-serving prices are plausible (3 to 150 UAH)', () {
      for (final r in recipes) {
        final c = calc.dishCost(r, portions: r.servings, cityId: 'kyiv');
        expect(c.perServing.kopecks, inInclusiveRange(300, 15000),
            reason: '${r.id}: ${c.perServing.uah}');
      }
    });

    test('Lviv demo prices are not above Kyiv', () {
      for (final r in recipes) {
        final k = calc.dishCost(r, portions: r.servings, cityId: 'kyiv');
        final l = calc.dishCost(r, portions: r.servings, cityId: 'lviv');
        expect(l.totalUsed.kopecks, lessThanOrEqualTo(k.totalUsed.kopecks), reason: r.id);
      }
    });
  });

  group('price source switch', () {
    final csv = _read('prices_demo.csv');

    test('manual_csv gives a provider that works', () async {
      final p = createPriceProvider(PriceSourceType.manualCsv,
          demoCsv: csv, observedAt: DateTime(2026, 10, 18));
      expect(p.sourceType, PriceSourceType.manualCsv);
      expect(await p.loadPrices('lviv'), isNotEmpty);
    });

    test('sources that do not exist yet fail loudly, not silently', () {
      for (final t in [PriceSourceType.partnerApi, PriceSourceType.userSubmitted]) {
        expect(
          () => createPriceProvider(t, demoCsv: csv, observedAt: DateTime(2026)),
          throwsUnsupportedError,
          reason: t.name,
        );
      }
      // site_collection needs its snapshot.
      expect(
        () => createPriceProvider(PriceSourceType.siteCollection,
            demoCsv: csv, observedAt: DateTime(2026)),
        throwsArgumentError,
      );
    });
    test('app config defaults to manual_csv', () {
      expect(const AppConfig(flavor: Flavor.prod).priceSource,
          PriceSourceType.manualCsv);
    });
  });

  group('parsers', () {
    test('reject unknown units and duplicate ids', () {
      expect(
        () => parseRecipes('[{"id":"a","title":"A","servings":1,"minutes":1,'
            '"ingredients":[{"id":"x","amount":1,"unit":"cup"}],"steps":["s"]}]'),
        throwsFormatException,
      );
      expect(
        () => parseIngredients('[{"id":"a","name":"A","aisle":"other"},'
            '{"id":"a","name":"B","aisle":"other"}]'),
        throwsFormatException,
      );
      expect(() => parseDemoPrices('h\nkyiv,a,1', observedAt: DateTime(2026)),
          throwsFormatException);
    });

    test('price rows accept an optional min_packs column', () {
      final rows = parseDemoPrices(
        'h\nkyiv,egg,10,pcs,6200\nkyiv,bread,600,g,3000,2',
        observedAt: DateTime(2026),
      );
      expect(rows[0].minPacks, 1);
      expect(rows[1].minPacks, 2);
      expect(
        () => parseDemoPrices('h\nkyiv,a,1,kg,100,0', observedAt: DateTime(2026)),
        throwsFormatException,
      );
    });

    test('demo provider returns only the requested city', () async {
      final provider = DemoPriceProvider(
        csv: _read('prices_demo.csv'),
        observedAt: DateTime(2026, 10, 18),
      );
      final kyiv = await provider.loadPrices('kyiv');
      expect(kyiv, isNotEmpty);
      expect(kyiv.every((p) => p.cityId == 'kyiv'), isTrue);
      expect(provider.sourceType, PriceSourceType.manualCsv);
    });
  });

  group('formatting', () {
    test('servings plural forms', () {
      expect(servingsText(1), '1 порція');
      expect(servingsText(2), '2 порції');
      expect(servingsText(4), '4 порції');
      expect(servingsText(5), '5 порцій');
      expect(servingsText(11), '11 порцій');
      expect(servingsText(12), '12 порцій');
      expect(servingsText(21), '21 порція');
      expect(servingsText(22), '22 порції');
    });

    test('money uses a decimal comma', () {
      expect(const Money.uah(20).uah, '20,00 грн');
      expect(const Money(1205).uah, '12,05 грн');
    });

    test('quantities keep the recipe unit and switch to kg and l', () {
      expect(formatQuantity(Quantity.of(300, Unit.g), preferred: Unit.g), '300 г');
      expect(formatQuantity(Quantity.of(1500, Unit.g), preferred: Unit.g), '1,5 кг');
      expect(formatQuantity(Quantity.of(2, Unit.tbsp), preferred: Unit.tbsp), '2 ст. л.');
      expect(formatQuantity(Quantity.of(0.5, Unit.pcs), preferred: Unit.pcs), '0,5 шт');
      expect(formatQuantity(Quantity.of(1200, Unit.ml)), '1,2 л');
    });
  });
}
