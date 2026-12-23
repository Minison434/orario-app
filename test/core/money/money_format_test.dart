import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/money/money_format.dart';
import 'package:my_app/core/money/money_parse.dart';

void main() {
  test('thousands are separated by a non-breaking space', () {
    expect(const Money.uah(0).uah, '0,00 грн');
    expect(const Money.uah(999).uah, '999,00 грн');
    expect(const Money.uah(1000).uah, '1\u00A0000,00 грн');
    expect(const Money.uah(1493, 90).uah, '1\u00A0493,90 грн');
    expect(const Money.uah(1111, 11).uah, '1\u00A0111,11 грн');
    expect(const Money.uah(100000).uah, '100\u00A0000,00 грн');
    expect(const Money.uah(1234567, 5).uah, '1\u00A0234\u00A0567,05 грн');
    expect(const Money(-123456705).uah, '-1\u00A0234\u00A0567,05 грн');
    expect(const Money(-5).uah, '-0,05 грн');
  });

  test('whole hryvnias are rounded half up and grouped the same way', () {
    String whole(Money m) => formatUah(m, withKopecks: false);
    expect(whole(const Money.uah(1493)), '1\u00A0493 грн');
    expect(whole(const Money.uah(2499, 50)), '2\u00A0500 грн');
    expect(whole(const Money.uah(999, 49)), '999 грн');
    expect(whole(const Money(-150)), '-2 грн');
    expect(whole(const Money(-49)), '0 грн');
    expect(formatUah(const Money.uah(2500), withKopecks: false, withCurrency: false), '2\u00A0500');
  });

  test('lists and plans show whole hryvnias, kopecks only under one hryvnia', () {
    expect(const Money(2477).uahShort, '25 грн');
    expect(const Money(149390).uahShort, '1\u00A0494 грн');
    expect(const Money(45).uahShort, '0,45 грн');
    expect(const Money(0).uahShort, '0 грн');
    expect(const Money(-2477).uahShort, '-25 грн');
    expect(const Money(-45).uahShort, '-0,45 грн');
    expect(const Money(99).uahShort, '0,99 грн');
    expect(const Money(100).uahShort, '1 грн');
  });

  test('the grouped form is parsed back, with either kind of space', () {
    for (final amount in const [Money.uah(1000), Money.uah(1493, 90), Money.uah(1000000)]) {
      final text = formatUah(amount, withCurrency: false);
      expect(parseUah(text), amount);
      expect(parseUah(text.replaceAll(thousandsSeparator, ' ')), amount);
    }
    expect(parseUah('10\u00A0000'), const Money.uah(10000));
  });

  test('a total of shown amounts adds up with its rows', () {
    const rows = [Money(7539), Money(7431)];
    expect([for (final r in rows) r.uahShort], ['75 грн', '74 грн']);
    expect(rows.map((r) => r.asShown).reduce((a, b) => a + b).uahShort, '149 грн');
    expect(const Money(7539 + 7431).uahShort, '150 грн');
    expect(const Money(45).asShown, const Money(45));
  });
}
