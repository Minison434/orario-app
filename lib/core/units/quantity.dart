import '../money/money.dart';

/// What a quantity measures. Mass and volume are linked only through
/// an ingredient density (see [Quantity.convertTo]).
enum Dimension { mass, volume, count }

/// Input units. Each unit knows how many milli-base-units it holds
/// (base units: gram, millilitre, piece).
enum Unit {
  g(Dimension.mass, 1000),
  kg(Dimension.mass, 1000000),
  ml(Dimension.volume, 1000),
  l(Dimension.volume, 1000000),
  tsp(Dimension.volume, 5000),
  tbsp(Dimension.volume, 15000),
  pcs(Dimension.count, 1000);

  const Unit(this.dimension, this.milliPerUnit);

  final Dimension dimension;
  final int milliPerUnit;
}

/// An amount stored as an integer number of milli-base-units
/// (1 g = 1000, 1 ml = 1000, 1 piece = 1000). No floating point errors.
class Quantity implements Comparable<Quantity> {
  const Quantity(this.milli, this.dimension);

  /// Creates a quantity from a human amount, e.g. `Quantity.of(0.5, Unit.kg)`.
  factory Quantity.of(num amount, Unit unit) =>
      Quantity((amount * unit.milliPerUnit).round(), unit.dimension);

  final int milli;
  final Dimension dimension;

  bool get isZero => milli == 0;

  Quantity operator +(Quantity other) {
    _checkSame(other);
    return Quantity(milli + other.milli, dimension);
  }

  /// Scales by numerator/denominator (for example portions / servings).
  Quantity scale(int numerator, int denominator) =>
      Quantity(roundDiv(milli * numerator, denominator), dimension);

  /// Converts to [target]. Mass and volume need [gramsPerLiter]; pieces and
  /// mass need [gramsPerPiece] (volume goes through mass, so both are
  /// needed). Returns null when the conversion is impossible.
  Quantity? convertTo(
    Dimension target, {
    int? gramsPerLiter,
    int? gramsPerPiece,
  }) {
    if (target == dimension) return this;

    final hasDensity = gramsPerLiter != null && gramsPerLiter > 0;
    final hasPiece = gramsPerPiece != null && gramsPerPiece > 0;

    // Everything is converted through mass (milli-grams).
    int? milliGrams;
    switch (dimension) {
      case Dimension.mass:
        milliGrams = milli;
      case Dimension.volume:
        if (hasDensity) milliGrams = roundDiv(milli * gramsPerLiter, 1000);
      case Dimension.count:
        if (hasPiece) milliGrams = milli * gramsPerPiece;
    }
    if (milliGrams == null) return null;

    switch (target) {
      case Dimension.mass:
        return Quantity(milliGrams, target);
      case Dimension.volume:
        return hasDensity ? Quantity(roundDiv(milliGrams * 1000, gramsPerLiter), target) : null;
      case Dimension.count:
        return hasPiece ? Quantity(roundDiv(milliGrams, gramsPerPiece), target) : null;
    }
  }

  void _checkSame(Quantity other) {
    if (other.dimension != dimension) {
      throw ArgumentError('Cannot combine $dimension and ${other.dimension}');
    }
  }

  @override
  int compareTo(Quantity other) {
    _checkSame(other);
    return milli.compareTo(other.milli);
  }

  @override
  bool operator ==(Object other) =>
      other is Quantity && other.milli == milli && other.dimension == dimension;

  @override
  int get hashCode => Object.hash(milli, dimension);

  @override
  String toString() => '${milli / 1000} ${switch (dimension) {
        Dimension.mass => 'g',
        Dimension.volume => 'ml',
        Dimension.count => 'pcs',
      }}';
}
