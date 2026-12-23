// How amounts of the shopping list are shown. Display only: the formulas keep
// the exact numbers.
import '../../../core/l10n/strings.dart';
import '../../../core/units/quantity.dart';
import '../../../core/units/quantity_format.dart';
import '../domain/shopping_list.dart';

/// A price for exactly this much means weighed goods.
const _weighedPack = Quantity(100000, Dimension.mass);

/// Whether [item] is sold by weight. [item] must have a price.
bool isWeighed(ShoppingItem item) => item.price!.packSize == _weighedPack;

/// What to buy. Weighed goods are one number ("600 г"), packaged goods are
/// "1 кг" for one pack and "2 × 350 г" for more. [item] must have a price.
String buyText(ShoppingItem item) {
  final packs = item.packs!;
  final size = item.price!.packSize;
  if (isWeighed(item)) return formatQuantity(item.ordered!);
  if (packs == 1) return formatQuantity(size);
  return S.packsText(packs, formatQuantity(size));
}

/// What is needed: pieces are rounded up to whole ones.
String neededText(Quantity q) => _roundedText(q, (milli) => (milli + 999) ~/ 1000 * 1000);

/// What stays: pieces are rounded down to whole ones.
String leftoverText(Quantity q) => _roundedText(q, (milli) => milli ~/ 1000 * 1000);

/// Grams and millilitres: below 10 up to a whole number, otherwise to the
/// nearest multiple of 5, with "≈" when that changes the number.
String _roundedText(Quantity q, int Function(int milli) wholePieces) {
  if (q.dimension == Dimension.count) {
    return formatQuantity(Quantity(wholePieces(q.milli), q.dimension));
  }
  final milli = q.milli < 10000 ? (q.milli + 999) ~/ 1000 * 1000 : (q.milli + 2500) ~/ 5000 * 5000;
  final text = formatQuantity(Quantity(milli, q.dimension));
  return milli == q.milli ? text : '≈ $text';
}
