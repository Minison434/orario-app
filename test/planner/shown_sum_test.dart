import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/features/planner/presentation/shown_sum.dart';

void main() {
  test('an incomplete sum is a lower bound, nothing priced has no sum', () {
    expect(shownSum(Money.uah(75), incomplete: false), startsWith('75'));
    expect(shownSum(Money.uah(75), incomplete: true), startsWith('від 75'));
    expect(shownSum(Money.zero, incomplete: true), 'ціни немає');
  });

  test('with an incomplete sum the budget rest is an upper bound, the excess a lower one', () {
    expect(shownRest('40 грн', over: false, incomplete: false), '40 грн');
    expect(shownRest('40 грн', over: false, incomplete: true), 'до 40 грн');
    expect(shownRest('40 грн', over: true, incomplete: true), 'від 40 грн');
  });
}
