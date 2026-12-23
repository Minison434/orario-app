import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/core/units/quantity_format.dart';

void main() {
  String grams(int milli) => formatQuantity(Quantity(milli, Dimension.mass));

  test('grams are whole from 20 g, small amounts keep the fraction', () {
    expect(grams(187500), '188 г');
    expect(grams(225000), '225 г');
    expect(grams(7500), '7,5 г');
    expect(grams(999600), '1 кг');
    expect(grams(1250000), '1,25 кг');
    expect(formatQuantity(const Quantity(62500, Dimension.volume)), '63 мл');
  });
}
