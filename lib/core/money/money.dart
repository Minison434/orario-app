/// Integer division rounded half up. Only for non-negative values.
int roundDiv(int numerator, int denominator) {
  assert(numerator >= 0 && denominator > 0);
  return (numerator * 2 + denominator) ~/ (denominator * 2);
}

/// Integer division rounded up. Only for non-negative values.
int ceilDiv(int numerator, int denominator) {
  assert(numerator >= 0 && denominator > 0);
  return (numerator + denominator - 1) ~/ denominator;
}

/// Money in kopecks (1 UAH = 100 kopecks). Never use double for money.
class Money implements Comparable<Money> {
  const Money(this.kopecks);

  const Money.uah(int hryvnias, [int kop = 0]) : kopecks = hryvnias * 100 + kop;

  static const zero = Money(0);

  final int kopecks;

  Money operator +(Money other) => Money(kopecks + other.kopecks);

  Money operator -(Money other) => Money(kopecks - other.kopecks);

  /// Multiplies by a whole number (for example packs).
  Money times(int factor) => Money(kopecks * factor);

  /// Multiplies by numerator/denominator, rounded half up to a kopeck.
  Money timesRatio(int numerator, int denominator) =>
      Money(roundDiv(kopecks * numerator, denominator));

  /// Divides into [parts] equal shares, rounded half up.
  Money dividedBy(int parts) => Money(roundDiv(kopecks, parts));

  @override
  int compareTo(Money other) => kopecks.compareTo(other.kopecks);

  @override
  bool operator ==(Object other) => other is Money && other.kopecks == kopecks;

  @override
  int get hashCode => kopecks.hashCode;

  @override
  String toString() {
    final sign = kopecks < 0 ? '-' : '';
    final abs = kopecks.abs();
    final kop = (abs % 100).toString().padLeft(2, '0');
    return '$sign${abs ~/ 100}.$kop грн';
  }
}
