import '../money/money.dart';
import '../money/money_format.dart';

/// User-visible texts of the prices and shopping period screens (Ukrainian).
abstract final class SPrices {

  static const noPrice = 'ціни немає';

  /// Month names in the genitive case, as used after "від".
  static const _monthsGenitive = [
    'січня', 'лютого', 'березня', 'квітня', 'травня', 'червня',
    'липня', 'серпня', 'вересня', 'жовтня', 'листопада', 'грудня',
  ];

  /// "частина цін демо; ціни не оновлювалися з травня"
  static String staleMixed(String month) =>
      'частина цін демо; ціни не оновлювалися з $month';

  /// "ціни не оновлювалися з травня"
  static String staleReal(String month) =>
      'ціни не оновлювалися з $month';

  /// Month in genitive; with " `<year>`" when [year] differs from [currentYear].
  static String monthText(DateTime date, int currentYear) {
    final month = _monthsGenitive[date.month - 1];
    return date.year == currentYear ? month : '$month ${date.year}';
  }

  /// "була акція: 45,00 грн за упаковку (03.12)"
  static String pastPromo(Money price, DateTime date) =>
      'була акція: ${price.uah} за упаковку (${_dayMonth(date)})';

  static String _dayMonth(DateTime d) =>
      '${d.day.toString().padLeft(2, '0')}.${d.month.toString().padLeft(2, '0')}';
}
