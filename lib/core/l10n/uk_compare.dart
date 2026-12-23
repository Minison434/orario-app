/// Ukrainian alphabet order for names (see [compareUk]).
const _alphabet = 'абвгґдеєжзиіїйклмнопрстуфхцчшщьюя';

/// Apostrophes that do not count in a name: ' ’ U+02BC.
const _skipped = {0x27, 0x2019, 0x02BC};

/// Sort key: Ukrainian letters in alphabet order, ASCII (digits, Latin) before
/// them, any other character after the letters. Case and apostrophes do not count.
List<int> _ukKey(String text) => [
      for (final unit in text.toLowerCase().runes)
        if (!_skipped.contains(unit))
          _alphabet.contains(String.fromCharCode(unit))
              ? 1000 + _alphabet.indexOf(String.fromCharCode(unit))
              : unit < 128
                  ? unit
                  : 2000 + unit,
    ];

/// Compares two names in Ukrainian alphabet order, ignoring case and apostrophes.
/// Returns 0 when the names are equal in this order.
int compareUk(String a, String b) {
  final ka = _ukKey(a);
  final kb = _ukKey(b);
  for (var i = 0; i < ka.length && i < kb.length; i++) {
    if (ka[i] != kb[i]) return ka[i].compareTo(kb[i]);
  }
  return ka.length.compareTo(kb.length);
}
