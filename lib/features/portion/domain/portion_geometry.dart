import 'dart:math';

/// The length of a cutlet in centimeters.
const double cutletLengthCm = 9.5;

/// The width of a cutlet in centimeters.
const double cutletWidthCm = 6.0;

/// The weight of a single cutlet in grams.
const int cutletGrams = 80;

/// Calculates the diameter of a mound based on its weight relative to a base weight.
double moundDiameterCm(double baseCm, double baseGrams, double grams) {
  if (grams <= 0) return 0;
  return baseCm * pow(grams / baseGrams, 1 / 3);
}

/// Calculates the diameter of the liquid surface in a spherical-cap bowl.
double bowlSurfaceDiameterCm(double volumeMl) {
  if (volumeMl <= 0) return 0;

  // A soup bowl that holds about 490 ml: inner top diameter 17 cm, depth 4 cm.
  const double topRadius = 8.5;
  const double depth = 4.0;
  // Sphere radius Rs = (r^2 + h^2) / (2h)
  final double rs = (pow(topRadius, 2) + pow(depth, 2)) / (2 * depth);
  final double maxVolume = (pi * pow(depth, 2) * (3 * rs - depth)) / 3;

  double x = depth;
  if (volumeMl >= maxVolume) {
    x = depth;
  } else {
    double low = 0.0;
    double high = depth;
    for (int i = 0; i < 60; i++) {
      double mid = (low + high) / 2;
      double vMid = (pi * pow(mid, 2) * (3 * rs - mid)) / 3;
      if (vMid < volumeMl) {
        low = mid;
      } else {
        high = mid;
      }
    }
    x = (low + high) / 2;
  }

  final double a = sqrt(2 * rs * x - pow(x, 2));
  return 2 * a;
}

/// Determines the number of cutlets to serve based on total weight.
int cutletCount(int totalGrams) {
  int count = (totalGrams / 155).round();
  if (count < 1) return 1;
  if (count > 4) return 4;
  return count;
}

/// Calculates the remaining weight for mashed potatoes after cutlets are accounted for.
int mashGrams(int totalGrams) {
  int count = cutletCount(totalGrams);
  int mash = totalGrams - (cutletGrams * count);
  return mash < 40 ? 40 : mash;
}
