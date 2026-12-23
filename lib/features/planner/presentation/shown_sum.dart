import '../../../core/l10n/s_common.dart';
import '../../../core/l10n/s_s4.dart';
import '../../../core/money/money.dart';
import '../../../core/money/money_format.dart';

/// The one way a sum of dish or purchase prices is written on screen.
/// [incomplete]: some price is missing, so the sum is a lower bound: "від 75 грн",
/// or "ціни немає" when nothing is priced at all.
String shownSum(Money total, {required bool incomplete, bool short = true}) {
  if (incomplete && total == Money.zero) return SCommon.noPrice;
  final text = short ? total.uahShort : total.uah;
  return incomplete ? SS4.atLeast(text) : text;
}

/// What is left of a budget, or how much is [over] it. With an [incomplete] sum
/// the rest is an upper bound ("до") and the excess a lower one ("від").
String shownRest(String amount, {required bool over, required bool incomplete}) =>
    !incomplete ? amount : (over ? SS4.atLeast(amount) : SS4.atMost(amount));
