import 'dart:math' as math;

/// What a dish is cooked in. Sizes are for the recipe's own number of servings
/// and are scaled to the chosen portions.
enum VesselKind { pot, pan, dish, bowl, tray }

class Vessel {
  const Vessel({required this.kind, required this.size});

  final VesselKind kind;

  /// Litres for pot, dish and bowl; diameter in centimetres for pan.
  final double size;

  /// Size needed for [portions] when the recipe is written for [servings].
  /// Volume grows with the portions, a pan's diameter with their square root.
  /// The result is rounded up to a size that is sold in shops.
  VesselSize scaled(int portions, int servings) {
    // A baking tray has no size to pick: it is only named.
    if (kind == VesselKind.tray) return const VesselSize(0, 1);
    final ratio = portions / servings;
    if (kind == VesselKind.pan) {
      final need = size * math.sqrt(ratio);
      return _pick(need, _panSizes);
    }
    return _pick(size * ratio, _litreSizes);
  }

  static const _litreSizes = [0.5, 1.0, 1.5, 2.0, 3.0, 4.0, 5.0, 6.0, 8.0, 10.0];
  static const _panSizes = [18.0, 20.0, 22.0, 24.0, 26.0, 28.0, 30.0, 32.0];

  VesselSize _pick(double need, List<double> sizes) {
    final fit = sizes.where((s) => s >= need - 0.001);
    if (fit.isNotEmpty) return VesselSize(fit.first, 1);
    // Bigger than anything common: use several of the largest.
    final biggest = sizes.last;
    final count = (need / biggest).ceil();
    return VesselSize(biggest, math.max(count, 2));
  }
}

/// A concrete size to show: [count] vessels of [size] each.
class VesselSize {
  const VesselSize(this.size, this.count);

  final double size;
  final int count;
}

/// Replaces the water tokens in a step. `{w:800}` is 800 ml for the recipe's own
/// servings; it is scaled to the chosen portions and written as ml or litres.
/// Everything else in the text is left as it is.
String renderStep(String step, int portions, int servings) {
  return step.replaceAllMapped(RegExp(r'\{w:(\d+)\}'), (m) {
    final base = int.parse(m.group(1)!);
    return formatVolume(base * portions / servings);
  });
}

/// "350 мл" or "1,5 л"; rounded to 50 ml (to 100 ml above a litre and a half).
String formatVolume(double ml) {
  if (ml < 1000) {
    final r = (ml / 50).round() * 50;
    return '${math.max(r, 50)} мл';
  }
  final r = (ml / 100).round() / 10;
  final text = r == r.roundToDouble() ? r.round().toString() : r.toString().replaceAll('.', ',');
  return '$text л';
}

/// "3" or "1,5" for a size in litres.
String formatSize(double v) =>
    v == v.roundToDouble() ? v.round().toString() : v.toString().replaceAll('.', ',');
