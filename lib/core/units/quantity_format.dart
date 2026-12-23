import 'quantity.dart';

const _unitLabels = {
  Unit.g: 'г',
  Unit.kg: 'кг',
  Unit.ml: 'мл',
  Unit.l: 'л',
  Unit.tsp: 'ч. л.',
  Unit.tbsp: 'ст. л.',
  Unit.pcs: 'шт',
};

/// The short name of a unit ("г", "ст. л.").
String unitLabel(Unit u) => _unitLabels[u]!;

/// Number with a decimal comma and no trailing zeros ("1,5", "300").
String formatNumber(double value) {
  var s = value.toStringAsFixed(2);
  if (s.contains('.')) {
    s = s.replaceFirst(RegExp(r'0+$'), '').replaceFirst(RegExp(r'\.$'), '');
  }
  return s.replaceAll('.', ',');
}

/// Shows [q] in its [preferred] unit (the one written in the recipe).
/// Grams and millilitres switch to kg / l from 1000.
String formatQuantity(Quantity q, {Unit? preferred}) {
  var unit = preferred ??
      switch (q.dimension) {
        Dimension.mass => Unit.g,
        Dimension.volume => Unit.ml,
        Dimension.count => Unit.pcs,
      };
  var amount = q.milli / unit.milliPerUnit;
  // Kitchen scales show whole grams: "188 г", not "187,5 г". Small amounts keep the fraction.
  if ((unit == Unit.g || unit == Unit.ml) && amount >= 20) amount = amount.roundToDouble();
  if (unit == Unit.g && amount >= 1000) {
    unit = Unit.kg;
    amount /= 1000;
  } else if (unit == Unit.ml && amount >= 1000) {
    unit = Unit.l;
    amount /= 1000;
  }
  return '${formatNumber(amount)} ${_unitLabels[unit]}';
}
