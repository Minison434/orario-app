import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

/// Small seeded generator (xorshift32): the same seed gives the same picture.
class CoverRandom {
  CoverRandom(int seed) : _s = (seed & 0xFFFFFFFF) == 0 ? 0x2545F491 : seed & 0xFFFFFFFF;

  int _s;

  double next() {
    _s ^= (_s << 13) & 0xFFFFFFFF;
    _s ^= _s >> 17;
    _s ^= (_s << 5) & 0xFFFFFFFF;
    _s &= 0xFFFFFFFF;
    return _s / 0x100000000;
  }

  double range(double a, double b) => a + (b - a) * next();

  double angle() => next() * 2 * math.pi;

  int below(int n) => (next() * n).floor().clamp(0, n - 1);
}

const _warmDark = Color(0xFF3B1D0C);
const _warmLight = Color(0xFFFFF7E4);

Color darken(Color c, double t) => Color.lerp(c, _warmDark, t)!;

Color lighten(Color c, double t) => Color.lerp(c, _warmLight, t)!;

Color alpha(Color c, double a) => c.withValues(alpha: a);

Offset polar(double angle, double radius) => Offset(math.cos(angle) * radius, math.sin(angle) * radius);

/// A smooth closed curve through the middles of the given points.
Path smoothClosed(List<Offset> pts) {
  final n = pts.length;
  Offset mid(Offset a, Offset b) => Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
  final start = mid(pts[n - 1], pts[0]);
  final path = Path()..moveTo(start.dx, start.dy);
  for (var i = 0; i < n; i++) {
    final m = mid(pts[i], pts[(i + 1) % n]);
    path.quadraticBezierTo(pts[i].dx, pts[i].dy, m.dx, m.dy);
  }
  return path..close();
}

/// Rotates [p] (built around the origin) and moves it to [at]. The path itself
/// is transformed, so gradients stay in screen space and the light stays fixed.
Path placed(Path p, Offset at, [double angle = 0]) {
  final c = math.cos(angle), s = math.sin(angle);
  final m = Float64List(16);
  m[0] = c;
  m[1] = s;
  m[4] = -s;
  m[5] = c;
  m[10] = 1;
  m[12] = at.dx;
  m[13] = at.dy;
  m[15] = 1;
  return p.transform(m);
}

/// Drawn food whose name is not a product id: the products that justify it.
const edibleSources = <String, Set<String>>{
  'bread': {'bread', 'toast_bread', 'baguette'},
  'peas': {'frozen_peas', 'green_peas'},
  'cream_swirl': {'cream', 'sour_cream', 'yogurt'},
  'white_sauce': {'mayonnaise', 'sour_cream', 'yogurt'},
  'red_sauce': {'ketchup', 'tomato_paste', 'tomato'},
  'ketchup': {'ketchup', 'tomato_paste'},
  'pizza_cheese': {'mozzarella', 'cheese', 'processed_cheese'},
  'grated_cheese': {'cheese', 'processed_cheese'},
  'spice_flecks': {'paprika', 'chili_flakes'},
  'oil': {'sunflower_oil', 'butter'},
  // The one exception: sesame comes with the bun.
  'sesame': {'burger_bun'},
  // Round slices of either sausage look the same.
  'sausages': {'sausages', 'boiled_sausage'},
  'beans': {'canned_beans', 'chickpeas'},
  'chicken': {'chicken_fillet', 'chicken_breast', 'chicken_drumsticks'},
};

/// The products without which [food] must not be drawn.
Set<String> productsBehind(String food) => edibleSources[food] ?? {food};

/// Drawing helpers shared by all painters. One unit is 1/100 of the vessel
/// radius; the light comes from the upper left.
class Brush {
  Brush(this.canvas, this.rnd, {required this.compact});

  /// When set, every edible thing that is drawn adds its name here; see
  /// [productsBehind]. Cooking effects (browning, sauce, sheen) are not food.
  static Set<String>? foodLog;

  /// Records a drawn food; every shape that shows a product calls it.
  void ate(String food) => foodLog?.add(food);

  final Canvas canvas;
  final CoverRandom rnd;

  /// Thumbnail: fewer and bigger shapes.
  final bool compact;

  /// Picks the number of shapes for the current size.
  int count(int full, int small) => compact ? small : full;

  /// An organic round shape.
  Path blob(Offset c, double rx, {double? ry, double wobble = 0.08, int n = 10, double angle = 0}) {
    final h = ry ?? rx;
    final pts = <Offset>[];
    for (var i = 0; i < n; i++) {
      final a = 2 * math.pi * i / n;
      final k = 1 + rnd.range(-wobble, wobble);
      pts.add(Offset(math.cos(a) * rx * k, math.sin(a) * h * k));
    }
    return placed(smoothClosed(pts), c, angle);
  }

  void fill(Path p, Color c) => canvas.drawPath(p, Paint()..color = c);

  void line(Path p, Color c, double width) => canvas.drawPath(
        p,
        Paint()
          ..color = c
          ..style = PaintingStyle.stroke
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..strokeWidth = width,
      );

  void dot(Offset c, double r, Color color) => canvas.drawCircle(c, r, Paint()..color = color);

  void oval(Offset c, double rx, double ry, Color color, [double angle = 0]) =>
      fill(placed(Path()..addOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2)), c, angle), color);

  /// Cheap shadow of one piece: the same shape, shifted to the lower right.
  void drop(Path p, [double lift = 2.4, double a = 0.22]) {
    fill(p.shift(Offset(lift * 0.75, lift)), alpha(_warmDark, a));
    if (!compact) fill(p.shift(Offset(lift * 1.3, lift * 1.8)), alpha(_warmDark, a * 0.35));
  }

  /// A shape with volume: shadow, light-to-dark fill and a thin darker edge.
  void solid(Path p, Color c, {double lift = 2.4, bool edge = true, double light = 0.16, double shade = 0.14}) {
    if (lift > 0) drop(p, lift);
    final b = p.getBounds();
    canvas.drawPath(
      p,
      Paint()
        ..shader = ui.Gradient.linear(
          b.topLeft,
          b.bottomRight,
          [lighten(c, light), c, darken(c, shade)],
          const [0, 0.5, 1],
        ),
    );
    if (edge) line(p, alpha(darken(c, 0.3), 0.55), compact ? 1.6 : 0.9);
  }

  /// A soft small highlight.
  void gloss(Offset c, double rx, double ry, [double a = 0.4, double angle = -0.7]) =>
      oval(c, rx, ry, alpha(const Color(0xFFFFFFFF), a), angle);

  /// A soft stain that blends into what is below.
  void stain(Offset c, double r, Color color, [double a = 1]) {
    canvas.drawCircle(
      c,
      r,
      Paint()..shader = ui.Gradient.radial(c, r, [alpha(color, a), alpha(color, a * 0.6), alpha(color, 0)], const [0, 0.55, 1]),
    );
  }

  /// Evenly spread places inside a circle (sunflower pattern with jitter).
  List<Offset> scatter(int n, double radius, {Offset center = Offset.zero, double jitter = 0.09}) {
    final turn = rnd.angle();
    return [
      for (var i = 0; i < n; i++)
        center +
            polar(turn + i * 2.39996, radius * math.sqrt((i + 0.5) / n)) +
            Offset(rnd.range(-jitter, jitter) * radius, rnd.range(-jitter, jitter) * radius),
    ];
  }
}
