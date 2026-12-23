import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/uk_compare.dart';

void main() {
  test('Ukrainian letters follow the alphabet, not the code points', () {
    expect(compareUk('Багет', 'Імбир'), lessThan(0));
    expect(compareUk('Імбир', 'Багет'), greaterThan(0));
    // г < ґ < д
    expect(compareUk('Гриб', 'Ґулаш'), lessThan(0));
    expect(compareUk('Ґулаш', 'Дим'), lessThan(0));
    expect(compareUk('Гриб', 'Дим'), lessThan(0));
    // є, і, ї sit between е/ж and й
    expect(compareUk('Єдність', 'Жито'), lessThan(0));
    expect(compareUk('Єдність', 'Еклер'), greaterThan(0));
    expect(compareUk('Іван', 'Йогурт'), lessThan(0));
    expect(compareUk('Їжак', 'Йогурт'), lessThan(0));
    expect(compareUk('Їжак', 'Іван'), greaterThan(0));
  });

  test('case is ignored', () {
    expect(compareUk('борошно', 'Борошно'), 0);
    expect(compareUk('СІЛЬ', 'сіль'), 0);
    expect(compareUk('сіль', 'Сода'), lessThan(0));
  });

  test('apostrophes are skipped', () {
    expect(compareUk('м\'ясо', 'мясо'), 0);
    expect(compareUk('м’ясо', 'мясо'), 0);
    expect(compareUk('мʼясо', 'мясо'), 0);
    expect(compareUk('м\'ясо', 'мяса'), greaterThan(0));
    expect(compareUk('ім\'я', 'імбир'), greaterThan(0));
  });

  test('digits and Latin come before Cyrillic, other characters after', () {
    expect(compareUk('1 яйце', 'Борошно'), lessThan(0));
    expect(compareUk('Apple', 'Аvокадо'), lessThan(0));
    expect(compareUk('Я', '€ сіль'), lessThan(0));
  });

  test('prefix sorts first', () {
    expect(compareUk('сіль', 'сіль морська'), lessThan(0));
  });
}
