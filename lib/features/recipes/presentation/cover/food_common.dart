import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'cover_spec.dart';
import 'ingredient_colors.dart';
import 'paint_kit.dart';
import 'piece_painters.dart';

/// Shapes shared by the compositions.
extension CommonFood on Brush {
  Path circlePath(double r, [Offset c = Offset.zero]) => Path()..addOval(Rect.fromCircle(center: c, radius: r));

  /// The visible product with [id], or a stand-in in its usual colour.
  CoverPiece named(String id) {
    final look = lookOf(id);
    return CoverPiece(id, look.color, look.accent, look.shape);
  }

  /// Herbs from the garnish list, a few at the given places.
  void herbs(CoverSpec s, List<Offset> at, [double size = 11]) {
    var i = 0;
    for (final p in at) {
      final dill = s.has(Garnish.dill), parsley = s.has(Garnish.parsley);
      if (dill && (!parsley || i.isEven)) {
        dillSprig(p, size * (compact ? 1.4 : 1.05), rnd.angle());
      } else if (parsley) {
        parsleyLeaf(p, size * (compact ? 1.2 : 0.85), rnd.angle());
      } else if (s.has(Garnish.springOnion)) {
        springRing(p, size * 0.55, const Color(0xFF5F8F32), rnd.angle());
      }
      i++;
    }
  }

  /// A heap of something soft: mash, sauce, rice.
  void mound(Offset at, double r, Color c, {double lift = 4}) {
    stain(at + Offset(r * 0.14, r * 0.2), r * 1.28, const Color(0xFF3B1D0C), 0.2);
    solid(blob(at, r, wobble: 0.07, n: 13), c, lift: lift, edge: false, light: 0.28, shade: 0.14);
  }

  /// A heaped fluffy mound of mash with fork ridges and a pat of butter.
  void mash(Offset at, double r, {required bool butter}) {
    ate('potato');
    const c = Color(0xFFF1D98E);
    Path fluffy(Offset o, double k) => smoothClosed([
          for (var i = 0; i < 18; i++)
            o + polar(2 * math.pi * i / 18, k * (i.isEven ? 1.07 : 0.91) * rnd.range(0.95, 1.05)),
        ]);
    stain(at + Offset(r * 0.14, r * 0.2), r * 1.28, const Color(0xFF3B1D0C), 0.2);
    solid(fluffy(at, r), c, lift: 5, light: 0.3, shade: 0.2);
    // The heap rises in two steps.
    solid(fluffy(at - Offset(r * 0.04, r * 0.08), r * 0.7), lighten(c, 0.14), lift: r * 0.13, edge: false, light: 0.35, shade: 0.14);
    final top = at - Offset(r * 0.08, r * 0.16);
    solid(fluffy(top, r * 0.42), lighten(c, 0.28), lift: r * 0.1, edge: false, light: 0.35, shade: 0.12);
    // Ridges left by a fork.
    for (var i = -2; i <= 2; i++) {
      final y = r * 0.19 * i + r * 0.14;
      final half = r * (0.72 - 0.1 * i.abs());
      final ridge = placed(
        Path()
          ..moveTo(-half, y)
          ..quadraticBezierTo(-half * 0.5, y - r * 0.14, 0, y)
          ..quadraticBezierTo(half * 0.5, y + r * 0.14, half, y - r * 0.04),
        at,
        -0.45,
      );
      final w = math.max(r * 0.055, 1.6);
      line(ridge.shift(Offset(w * 0.5, w * 0.8)), alpha(darken(c, 0.3), 0.55), w);
      line(ridge, lighten(c, 0.7), w);
    }
    if (butter) {
      ate('butter');
      stain(top, r * 0.44, const Color(0xFFF2AE18), 0.9);
      final pat = Path()..addRRect(RRect.fromLTRBR(-r * 0.19, -r * 0.14, r * 0.19, r * 0.14, Radius.circular(r * 0.05)));
      solid(placed(pat, top, -0.3), const Color(0xFFFFCE3A), lift: r * 0.07, light: 0.4, shade: 0.12);
      gloss(top + Offset(-r * 0.08, -r * 0.05), r * 0.08, r * 0.04, 0.8);
    }
  }

  /// Grains of rice, buckwheat or millet on a heap.
  void grainHeap(Offset at, double r, Color c, {int density = 110}) {
    mound(at, r, darken(c, 0.04));
    if (compact) {
      for (final p in scatter(7, r * 0.72, center: at)) {
        oval(p, r * 0.13, r * 0.085, lighten(c, 0.3), rnd.angle());
      }
      return;
    }
    final n = (density * r * r / 3600).round().clamp(12, 260);
    var i = 0;
    for (final p in scatter(n, r * 0.92, center: at, jitter: 0.05)) {
      final a = rnd.angle();
      oval(p + const Offset(0.8, 1.2), 4.2, 2.5, alpha(darken(c, 0.4), 0.3), a);
      oval(p, 4.2, 2.5, i % 3 == 0 ? darken(c, 0.1) : lighten(c, i % 3 == 1 ? 0.35 : 0.14), a);
      i++;
    }
  }

  /// Cucumber and tomato slices beside a main dish, those the recipe has.
  void freshSide(CoverSpec spec, Offset at, double s) {
    final cucumber = named('cucumber'), tomato = named('tomato');
    if (spec.backs('cucumber')) {
      slice(at + Offset(-s * 1.2, s * 0.3), s, cucumber.color, cucumber.accent!, 'cucumber');
      slice(at + Offset(-s * 0.3, -s * 0.3), s, cucumber.color, cucumber.accent!, 'cucumber');
    }
    if (spec.backs('tomato')) {
      wedge(at + Offset(s * 0.8, s * 0.2), s * 1.15, tomato.color, tomato.accent!, -0.6, food: 'tomato', seeds: true);
      if (!compact) {
        wedge(at + Offset(s * 0.2, s * 1.1), s, tomato.color, tomato.accent!, 0.5, food: 'tomato', seeds: true);
      }
    }
  }

  /// A round dipping bowl with sauce.
  void sauceBowl(Offset at, double r, Color sauce) {
    solid(circlePath(r, at), const Color(0xFFF4EEE2), lift: 4, light: 0.4, shade: 0.14);
    solid(circlePath(r * 0.76, at), sauce, lift: 0, edge: false, light: 0.2, shade: 0.12);
    gloss(at + Offset(-r * 0.28, -r * 0.3), r * 0.22, r * 0.12, 0.45);
  }
}
