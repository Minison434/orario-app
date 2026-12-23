import '../../../core/l10n/s_prices.dart';
import '../../../core/l10n/s_q1.dart';
import '../../planner/domain/cost_calculator.dart';
import '../domain/price_book.dart';

String _date(DateTime d) =>
    '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}.${d.year}';

/// Source name used for bundled demo prices.
const demoSource = SQ1.demoSource;

/// Note under a price, only when the price is not fully real:
/// - only demo prices: "демо-ціна, дата"
/// - a mix: "частина цін демо, дата"; if stale, "частина цін демо; ціни не оновлювалися з `<month>`"
/// - real prices only: if stale, "ціни не оновлювалися з `<month>`" (wins over approximate);
///   otherwise "ціни орієнтовні, дата" when [approximate], else empty (no caption; the source stays in the data)
/// [today] defaults to now; it decides staleness and whether the year is shown.
String priceLabelFrom({
  required Set<String> sources,
  required DateTime? date,
  bool approximate = false,
  DateTime? today,
}) {
  if (date == null) return SPrices.noPrice;
  final real = sources.where((s) => s != demoSource).toList();
  if (real.isEmpty) return SQ1.demoPrice(_date(date));
  final now = today ?? DateTime.now();
  final stale = isPriceStale(date, now);
  final month = SPrices.monthText(date, now.year);
  if (sources.contains(demoSource)) {
    return stale
        ? SPrices.staleMixed(month)
        : SQ1.partDemo(_date(date));
  }
  if (stale) return SPrices.staleReal(month);
  return approximate ? SQ1.approximate(_date(date)) : '';
}

String priceLabel(DishCost cost, {bool approximate = false, DateTime? today}) =>
    priceLabelFrom(
      sources: cost.sourceRefs,
      date: cost.oldestObservedAt,
      approximate: approximate,
      today: today,
    );
