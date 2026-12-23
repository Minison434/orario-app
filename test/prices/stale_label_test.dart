import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_prices.dart';
import 'package:my_app/features/prices/presentation/price_label.dart';

void main() {
  final today = DateTime(2026, 12, 20);

  group('stale label (E11)', () {
    test('30 days old is not stale, 31 days is', () {
      final date = DateTime(2026, 11, 20);
      expect(priceLabelFrom(sources: {'silpo.ua'}, date: date, today: today), '');
      expect(
        priceLabelFrom(sources: {'silpo.ua'}, date: date, today: DateTime(2026, 12, 21)),
        SPrices.staleReal('листопада'),
      );
    });

    test('year is shown when the price year differs from today', () {
      expect(
        priceLabelFrom(sources: {'silpo.ua'}, date: DateTime(2025, 11, 20), today: DateTime(2026, 12, 22)),
        SPrices.staleReal('листопада 2025'),
      );
    });

    test('mixed prices: stale says so, fresh keeps the demo caption', () {
      expect(
        priceLabelFrom(sources: {'silpo.ua', 'демо'}, date: DateTime(2026, 10, 18), today: DateTime(2026, 12, 22)),
        SPrices.staleMixed('жовтня'),
      );
      expect(
        priceLabelFrom(sources: {'silpo.ua', 'демо'}, date: DateTime(2026, 12, 10), today: today),
        'частина цін демо, 10.12.2026',
      );
    });

    test('demo only is unchanged even when old', () {
      expect(
        priceLabelFrom(sources: {'демо'}, date: DateTime(2026, 10, 18), today: DateTime(2026, 12, 22)),
        'демо-ціна, 18.10.2026',
      );
    });

    test('stale real prices win over approximate', () {
      expect(
        priceLabelFrom(
          sources: {'silpo.ua'},
          date: DateTime(2026, 10, 18),
          approximate: true,
          today: DateTime(2026, 12, 22),
        ),
        SPrices.staleReal('жовтня'),
      );
    });
  });
}
