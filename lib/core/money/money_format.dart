import 'money.dart';

/// Separator between groups of three digits: a non-breaking space, so an amount
/// never wraps in the middle.
const thousandsSeparator = '\u00A0';

/// The only place that turns money into text: "1 493,90 грн".
///
/// [withKopecks] false rounds half up to whole hryvnias ("1 494 грн").
/// [withCurrency] false leaves "грн" out, for text fields and "N з M" labels.
String formatUah(Money amount, {bool withKopecks = true, bool withCurrency = true}) {
  var abs = amount.kopecks.abs();
  if (!withKopecks) abs = roundDiv(abs, 100) * 100;
  final sign = amount.kopecks < 0 && abs > 0 ? '-' : '';
  final hryvnias = (abs ~/ 100).toString().replaceAllMapped(
        RegExp(r'\d(?=(\d{3})+$)'),
        (m) => '${m[0]}$thousandsSeparator',
      );
  final kopecks = withKopecks ? ',${(abs % 100).toString().padLeft(2, '0')}' : '';
  return '$sign$hryvnias$kopecks${withCurrency ? ' грн' : ''}';
}

/// A whole number with thousands grouped: "6 000" (kcal and other counts).
String groupedInt(int n) {
  final digits = n.abs().toString().replaceAllMapped(
        RegExp(r'\d(?=(\d{3})+$)'),
        (m) => '${m[0]}$thousandsSeparator',
      );
  return n < 0 ? '-$digits' : digits;
}

extension MoneyFormat on Money {
  /// Ukrainian style: "12,05 грн". Whole amounts keep two digits ("20,00 грн").
  String get uah => formatUah(this);

  /// The amount [uahShort] shows, for totals that stand next to their rows: a sum of
  /// these always adds up on the screen (75 + 74 is 149, not a rounded 149,70).
  Money get asShown => kopecks < 100 ? this : Money(roundDiv(kopecks, 100) * 100);

  /// For lists and plans, where prices are estimates: whole hryvnias ("1 494 грн"). Below one hryvnia the kopecks stay ("0,45 грн"), a price never shows as zero.
  String get uahShort => kopecks.abs() < 100 && kopecks != 0 ? uah : formatUah(this, withKopecks: false);
}
