import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'cover_spec.dart';
import 'ingredient_colors.dart';
import 'paint_kit.dart';

/// Single pieces of food. [s] is roughly the half size of the piece.
extension PiecePainters on Brush {
  void piece(CoverPiece p, Offset at, double s, [double? angle]) {
    final a = angle ?? rnd.angle();
    if (p.shape != PieceShape.none) ate(p.id);
    switch (p.shape) {
      case PieceShape.none:
        break;
      case PieceShape.cube:
        cube(at, s, p.color, a, crust: p.id == 'bread' || p.id == 'toast_bread' ? p.accent : null);
        if (p.id == 'crab_sticks') {
          line(placed(Path()..moveTo(-s * 0.8, -s * 0.5)..lineTo(s * 0.8, -s * 0.5), at, a), p.accent!, s * 0.5);
        }
      case PieceShape.slice:
        slice(at, s, p.color, p.accent ?? darken(p.color, 0.15), p.id);
      case PieceShape.wedge:
        wedge(at, s * 1.2, p.color, p.accent ?? darken(p.color, 0.2), a, food: p.id, seeds: p.id == 'tomato');
      case PieceShape.strip:
        if (p.id == 'bacon') {
          bacon(at, s * 1.4, a);
        } else {
          strip(at, s * 1.4, s * 0.42, p.color, a);
        }
      case PieceShape.ring:
        ring(at, s * 0.9, p.color, p.accent ?? p.color, a, food: p.id);
      case PieceShape.leaf:
        leaf(at, s * 1.3, p.color, a, food: p.id);
      case PieceShape.chunk:
        chunk(at, s * 1.05, p.color, a);
      case PieceShape.crumb:
        crumbs(at, s, p.color);
      case PieceShape.grain:
        for (var i = 0; i < 3; i++) {
          final o = at + polar(a + i * 2.1, s * 0.55);
          solid(blob(o, s * 0.42, ry: s * 0.28, angle: a + i), p.color, lift: 1);
        }
      case PieceShape.bean:
        bean(at, s * 0.8, p.color, a, food: p.id);
      case PieceShape.pea:
        for (var i = 0; i < (compact ? 1 : 3); i++) {
          pea(at + polar(a + i * 2.1, i == 0 ? 0 : s * 0.9), s * (compact ? 0.75 : 0.5), p.color, food: p.id);
        }
      case PieceShape.floret:
        if (p.id == 'cauliflower') {
          cauliflowerHead(at, s * 1.1, p.color);
        } else {
          floret(at, s * 1.1, p.color, a);
        }
      case PieceShape.mushroom:
        mushroom(at, s * 1.1, a);
      case PieceShape.noodle:
        curl(at, s * 1.3, p.color, a);
      case PieceShape.berry:
        berry(at, s * 0.62, p.color, food: p.id);
      case PieceShape.nut:
        walnut(at, s * 0.8, a);
      case PieceShape.egg:
        halfEgg(at, s * 1.2, a);
    }
  }

  void cube(Offset at, double s, Color c, double angle, {Color? crust}) {
    final pts = [
      for (var i = 0; i < 4; i++) polar(math.pi / 4 + i * math.pi / 2, s * 1.2 * rnd.range(0.88, 1.1)),
    ];
    final path = Path();
    for (var i = 0; i < 4; i++) {
      final a = pts[i], b = pts[(i + 1) % 4];
      final from = Offset.lerp(a, b, 0.2)!, to = Offset.lerp(a, b, 0.8)!;
      if (i == 0) path.moveTo(from.dx, from.dy);
      path.lineTo(to.dx, to.dy);
      final next = Offset.lerp(b, pts[(i + 2) % 4], 0.2)!;
      path.quadraticBezierTo(b.dx, b.dy, next.dx, next.dy);
    }
    path.close();
    solid(placed(path, at, angle), c, light: 0.22);
    if (crust != null) line(placed(path, at, angle), alpha(crust, 0.8), s * 0.18);
    if (!compact) gloss(at + Offset(-s * 0.3, -s * 0.35), s * 0.34, s * 0.16, 0.28);
  }

  void slice(Offset at, double s, Color inner, Color skin, String id) {
    ate(id);
    final outer = blob(at, s, wobble: 0.03);
    solid(outer, skin, edge: false);
    final flesh = blob(at, s * (id == 'banana' ? 0.86 : 0.8), wobble: 0.04);
    solid(flesh, inner, lift: 0, edge: false, light: 0.2, shade: 0.06);
    if (compact) return;
    switch (id) {
      case 'cucumber' || 'pickled_cucumbers' || 'zucchini' || 'eggplant':
        for (var i = 0; i < 6; i++) {
          final a = i * math.pi / 3;
          oval(at + polar(a, s * 0.36), s * 0.11, s * 0.06, alpha(darken(inner, 0.22), 0.8), a);
        }
      case 'carrot':
        line(blob(at, s * 0.4, wobble: 0.1), alpha(lighten(inner, 0.45), 0.8), s * 0.1);
      case 'banana':
        for (var i = 0; i < 3; i++) {
          final a = i * 2 * math.pi / 3 + 0.4;
          line(Path()..moveTo(at.dx, at.dy)..lineTo(at.dx + math.cos(a) * s * 0.45, at.dy + math.sin(a) * s * 0.45),
              alpha(darken(inner, 0.25), 0.7), s * 0.09);
          dot(at + polar(a + 0.8, s * 0.28), s * 0.07, const Color(0xFF7A5A34));
        }
      case 'sausages' || 'radish':
        stain(at - Offset(s * 0.2, s * 0.2), s * 0.6, lighten(inner, 0.35), 0.7);
      default:
        break;
    }
  }

  void wedge(Offset at, double s, Color flesh, Color skin, double angle, {required String food, bool seeds = false}) {
    ate(food);
    final body = Path()
      ..moveTo(-s, -s * 0.1)
      ..quadraticBezierTo(0, -s * 0.55, s, -s * 0.1)
      ..quadraticBezierTo(s * 0.55, s * 0.82, 0, s * 0.8)
      ..quadraticBezierTo(-s * 0.55, s * 0.82, -s, -s * 0.1)
      ..close();
    solid(placed(body, at, angle), flesh, light: 0.2);
    final rind = Path()
      ..moveTo(-s * 0.95, -s * 0.02)
      ..cubicTo(-s * 0.55, s, s * 0.55, s, s * 0.95, -s * 0.02);
    line(placed(rind, at, angle), skin, s * 0.2);
    if (seeds && !compact) {
      final pulp = Path()..addOval(Rect.fromCenter(center: Offset(0, s * 0.1), width: s * 0.9, height: s * 0.5));
      fill(placed(pulp, at, angle), alpha(lighten(flesh, 0.28), 0.8));
      for (var i = 0; i < 4; i++) {
        final o = Offset((i - 1.5) * s * 0.2, s * (0.06 + (i % 2) * 0.12));
        oval(at + _turn(o, angle), s * 0.07, s * 0.05, const Color(0xFFF6D98A), angle);
      }
    }
  }

  Offset _turn(Offset o, double a) =>
      Offset(o.dx * math.cos(a) - o.dy * math.sin(a), o.dx * math.sin(a) + o.dy * math.cos(a));

  /// A shred: a bent band with round ends, [len] is half its length.
  void strip(Offset at, double len, double width, Color c, double angle) {
    final bend = rnd.range(-0.7, 0.7) * len;
    final path = Path()
      ..moveTo(-len * 0.9, 0)
      ..quadraticBezierTo(0, bend, len * 0.9, 0);
    final p = placed(path, at, angle);
    final w = width * 0.85;
    line(p.shift(const Offset(1.4, 2.2)), const Color(0x383B1D0C), w);
    line(p, darken(c, 0.14), w);
    line(p.shift(Offset(-w * 0.08, -w * 0.12)), c, w * 0.72);
    line(p.shift(Offset(-w * 0.16, -w * 0.24)), lighten(c, 0.3), w * 0.22);
  }

  void bacon(Offset at, double len, double angle) {
    ate('bacon');
    Path wave(double dy) => Path()
      ..moveTo(-len, dy)
      ..cubicTo(-len * 0.4, dy - len * 0.35, len * 0.3, dy + len * 0.35, len, dy);
    final body = placed(wave(0), at, angle);
    line(body.shift(const Offset(1.8, 2.4)), const Color(0x333B1D0C), len * 0.44);
    line(body, const Color(0xFFA63F2F), len * 0.44);
    line(placed(wave(-len * 0.05), at, angle), const Color(0xFFEBC3A0), len * 0.11);
    line(placed(wave(len * 0.13), at, angle), const Color(0xFFD98A68), len * 0.06);
  }

  void ring(Offset at, double s, Color c, Color skin, double angle, {required String food}) {
    ate(food);
    final path = placed(
      Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: s), 0, rnd.range(2.6, 4.4)),
      at,
      angle,
    );
    line(path.shift(const Offset(1.4, 2)), const Color(0x2E3B1D0C), s * 0.3);
    line(path, darken(c, 0.14), s * 0.3);
    line(path.shift(const Offset(-0.5, -0.7)), lighten(c, 0.3), s * 0.14);
  }

  void leaf(Offset at, double s, Color c, double angle, {required String food}) {
    ate(food);
    final pts = <Offset>[];
    const n = 16;
    for (var i = 0; i < n; i++) {
      final a = 2 * math.pi * i / n;
      final ruffle = i.isEven ? 1.1 : 0.88;
      pts.add(Offset(math.cos(a) * s * ruffle, math.sin(a) * s * 0.66 * ruffle * rnd.range(0.9, 1.1)));
    }
    solid(placed(smoothClosed(pts), at, angle), c, light: 0.24, shade: 0.2);
    final vein = Path()
      ..moveTo(-s * 0.85, 0)
      ..quadraticBezierTo(0, s * 0.1, s * 0.7, -s * 0.05);
    line(placed(vein, at, angle), alpha(lighten(c, 0.45), 0.85), s * 0.09);
    if (!compact) {
      for (var i = -1; i <= 1; i++) {
        final x = i * s * 0.35;
        for (final side in const [-1.0, 1.0]) {
          line(placed(Path()..moveTo(x, 0)..lineTo(x + s * 0.22, side * s * 0.34), at, angle),
              alpha(lighten(c, 0.4), 0.5), s * 0.04);
        }
      }
    }
  }

  void chunk(Offset at, double s, Color c, double angle) {
    final path = blob(at, s * 1.1, ry: s * 0.88, wobble: 0.16, n: 7, angle: angle);
    solid(path, c, light: 0.18, shade: 0.2);
    if (!compact) {
      for (var i = 0; i < 2; i++) {
        final o = at + Offset(rnd.range(-0.4, 0.3) * s, rnd.range(-0.4, 0.3) * s);
        oval(o, s * 0.3, s * 0.12, alpha(lighten(c, 0.35), 0.55), angle);
      }
    }
  }

  void crumbs(Offset at, double s, Color c) {
    for (var i = 0; i < (compact ? 3 : 6); i++) {
      final o = at + Offset(rnd.range(-1, 1) * s, rnd.range(-1, 1) * s);
      solid(blob(o, s * (compact ? 0.55 : 0.4), wobble: 0.25, n: 6), c, lift: 1.2, edge: false, light: 0.2);
    }
  }

  void bean(Offset at, double s, Color c, double angle, {required String food}) {
    ate(food);
    final path = Path()
      ..moveTo(-s, 0)
      ..cubicTo(-s, -s, s, -s, s, 0)
      ..cubicTo(s, s * 0.8, s * 0.35, s * 0.25, 0, s * 0.35)
      ..cubicTo(-s * 0.35, s * 0.45, -s, s * 0.8, -s, 0)
      ..close();
    solid(placed(path, at, angle), c, lift: 1.6, light: 0.25);
    gloss(at + Offset(-s * 0.25, -s * 0.3), s * 0.28, s * 0.13, 0.35);
  }

  void pea(Offset at, double s, Color c, {required String food}) {
    ate(food);
    solid(Path()..addOval(Rect.fromCircle(center: at, radius: s)), c, lift: 1.2, light: 0.3);
    if (!compact) gloss(at + Offset(-s * 0.3, -s * 0.35), s * 0.28, s * 0.2, 0.45);
  }

  void berry(Offset at, double s, Color c, {required String food}) {
    ate(food);
    solid(blob(at, s, wobble: 0.07, n: 8), c, lift: 1.8, light: 0.2, shade: 0.3);
    gloss(at + Offset(-s * 0.32, -s * 0.36), s * 0.3, s * 0.2, 0.5);
  }

  /// A floret lying on its side: a branching stem under one bumpy crown.
  void floret(Offset at, double s, Color c, double angle) {
    ate('broccoli');
    Offset p(double x, double y) => at + _turn(Offset(x * s, y * s), angle);
    final stem = Path()
      ..moveTo(-s * 0.2, s * 1.08)
      ..quadraticBezierTo(-s * 0.12, s * 0.5, -s * 0.66, -s * 0.12)
      ..lineTo(-s * 0.3, -s * 0.34)
      ..lineTo(-s * 0.1, s * 0.12)
      ..lineTo(-s * 0.1, -s * 0.4)
      ..lineTo(s * 0.1, -s * 0.4)
      ..lineTo(s * 0.1, s * 0.12)
      ..lineTo(s * 0.3, -s * 0.34)
      ..lineTo(s * 0.66, -s * 0.12)
      ..quadraticBezierTo(s * 0.12, s * 0.5, s * 0.2, s * 1.08)
      ..close();
    final pale = Color.lerp(c, const Color(0xFFC9D488), 0.6)!;
    solid(placed(stem, at, angle), pale, lift: 2.4, light: 0.2, shade: 0.16);
    // A wide dome with a scalloped edge; the branches show under it.
    const lumps = [(-0.58, -0.3, 0.32), (-0.34, -0.66, 0.34), (0.06, -0.8, 0.36), (0.44, -0.62, 0.33), (0.62, -0.26, 0.31)];
    var crown = Path()..addOval(Rect.fromCircle(center: p(0, -0.46), radius: s * 0.44));
    for (final (x, y, k) in lumps) {
      crown = Path.combine(
          PathOperation.union, crown, Path()..addOval(Rect.fromCircle(center: p(x, y), radius: s * k)));
    }
    solid(crown, c, lift: 2.4, light: 0.35, shade: 0.2);
    canvas.save();
    canvas.clipPath(crown);
    for (var i = 0; i < (compact ? 0 : 16); i++) {
      final d = p(0, -0.5) + polar(i * 2.39996, s * 0.74 * math.sqrt((i + 0.5) / 16));
      dot(d + const Offset(0.8, 1.2), s * 0.09, alpha(darken(c, 0.3), 0.4));
      dot(d, s * 0.08, alpha(lighten(c, 0.45), 0.75));
    }
    canvas.restore();
  }

  /// Rings of spring onion.
  void springRing(Offset at, double s, Color c, double angle) {
    ring(at, s, c, c, angle, food: 'spring_onion');
  }

  /// A cauliflower floret from above: a tight bunch of round buds, no stem.
  void cauliflowerHead(Offset at, double s, Color c, {bool golden = false}) {
    ate('cauliflower');
    stain(at + Offset(s * 0.18, s * 0.34), s * 1.2, const Color(0xFF3B1D0C), 0.4);
    final n = 5 + rnd.below(3);
    final turn = rnd.angle();
    void bud(Offset o, double r) =>
        solid(blob(o, r, wobble: 0.04), c, lift: 1.2, light: 0.35, shade: 0.14);
    for (var i = 0; i < n; i++) {
      bud(at + polar(turn + i * 2 * math.pi / n, s * rnd.range(0.52, 0.62)), s * rnd.range(0.34, 0.5));
    }
    bud(at + Offset(-s * 0.08, -s * 0.1), s * 0.56);
    if (golden) {
      final patches = 2 + rnd.below(2);
      final from = rnd.angle();
      for (var i = 0; i < patches; i++) {
        stain(at + polar(from + i * 2 * math.pi / patches, s * 0.36), s * 0.44, const Color(0xFFC7760F), 0.95);
      }
    }
  }

  void mushroom(Offset at, double s, double angle) {
    ate('mushrooms');
    final path = Path()
      ..moveTo(-s, 0)
      ..cubicTo(-s, -s * 1.15, s, -s * 1.15, s, 0)
      ..quadraticBezierTo(s * 0.9, s * 0.25, s * 0.35, s * 0.15)
      ..quadraticBezierTo(s * 0.24, s * 0.5, s * 0.32, s * 0.85)
      ..quadraticBezierTo(0, s * 1.05, -s * 0.32, s * 0.85)
      ..quadraticBezierTo(-s * 0.24, s * 0.5, -s * 0.35, s * 0.15)
      ..quadraticBezierTo(-s * 0.9, s * 0.25, -s, 0)
      ..close();
    solid(placed(path, at, angle), const Color(0xFFD9B98F), light: 0.3);
    final cap = Path()
      ..moveTo(-s * 0.92, -s * 0.08)
      ..cubicTo(-s * 0.9, -s * 1.05, s * 0.9, -s * 1.05, s * 0.92, -s * 0.08);
    line(placed(cap, at, angle), const Color(0xFF8E6141), s * 0.2);
  }

  /// A short noodle curl.
  void curl(Offset at, double s, Color c, double angle) {
    final path = Path()
      ..moveTo(-s, 0)
      ..cubicTo(-s * 0.45, -s * 0.9, s * 0.1, s * 0.9, s, -s * 0.1);
    final p = placed(path, at, angle);
    line(p.shift(const Offset(1, 1.6)), const Color(0x333B1D0C), s * 0.28);
    line(p, darken(c, 0.1), s * 0.28);
    line(p.shift(const Offset(-0.4, -0.6)), lighten(c, 0.3), s * 0.13);
  }

  void walnut(Offset at, double s, double angle) {
    ate('walnuts');
    const c = Color(0xFFB07C48);
    solid(blob(at, s * 1.15, ry: s * 0.92, wobble: 0.14, n: 9, angle: angle), c, light: 0.22);
    final mid = Path()
      ..moveTo(-s, 0)
      ..cubicTo(-s * 0.4, -s * 0.3, s * 0.1, s * 0.3, s, 0);
    line(placed(mid, at, angle), alpha(darken(c, 0.4), 0.8), s * 0.16);
    if (!compact) {
      for (final y in [-0.45, 0.45]) {
        final g = Path()
          ..moveTo(-s * 0.55, y * s)
          ..quadraticBezierTo(0, y * s * 0.5, s * 0.5, y * s);
        line(placed(g, at, angle), alpha(darken(c, 0.35), 0.6), s * 0.11);
      }
    }
  }

  /// A peeled egg half: white with a round yolk.
  void halfEgg(Offset at, double s, double angle) {
    ate('egg');
    solid(blob(at, s * 1.08, ry: s * 0.82, wobble: 0.03, angle: angle), const Color(0xFFFBF7EA), light: 0.3, shade: 0.1);
    final y = at + _turn(Offset(s * 0.12, 0), angle);
    solid(blob(y, s * 0.46, wobble: 0.05), const Color(0xFFF2B126), lift: 0, edge: false, light: 0.25);
    gloss(y + Offset(-s * 0.15, -s * 0.16), s * 0.14, s * 0.09, 0.5);
  }

  /// A feathery sprig of dill.
  void dillSprig(Offset at, double s, double angle) {
    ate('dill');
    const c = Color(0xFF3F6B2A);
    final w = compact ? s * 0.24 : s * 0.11;
    final stem = Path()
      ..moveTo(-s, 0)
      ..quadraticBezierTo(0, -s * 0.18, s, 0);
    line(placed(stem, at, angle), c, w);
    for (var i = 0; i < (compact ? 2 : 4); i++) {
      final x = -s * 0.6 + i * s * (compact ? 0.8 : 0.42);
      for (final side in const [-1.0, 1.0]) {
        final b = Path()
          ..moveTo(x, -s * 0.08)
          ..quadraticBezierTo(x + s * 0.2, side * s * 0.2, x + s * 0.45, side * s * 0.52);
        line(placed(b, at, angle), i.isEven ? c : lighten(c, 0.16), w * 0.85);
      }
    }
  }

  void parsleyLeaf(Offset at, double s, double angle) {
    ate('parsley');
    const c = Color(0xFF4C8732);
    for (final d in const [-0.95, 0.0, 0.95]) {
      final o = at + polar(angle + d, s * 0.55);
      solid(blob(o, s * 0.55, ry: s * 0.4, wobble: 0.22, n: 9, angle: angle + d), c, lift: 1.2, edge: false, light: 0.22);
      line(Path()..moveTo(at.dx, at.dy)..lineTo(o.dx, o.dy), alpha(lighten(c, 0.35), 0.8), s * 0.09);
    }
  }

  /// A spoonful of something thick and white with a swirl.
  void dollop(Offset at, double r, {required String food, Color c = const Color(0xFFFBF7EC)}) {
    ate(food);
    stain(at, r * 1.4, c, 0.45);
    solid(blob(at, r, wobble: 0.1, n: 11), c, lift: 2, edge: false, light: 0.3, shade: 0.08);
    final swirl = Path();
    final turn = rnd.angle();
    for (var i = 0; i <= 26; i++) {
      final t = i / 26;
      final p = at + polar(turn + t * 8.5, r * 0.66 * (1 - t * 0.85));
      i == 0 ? swirl.moveTo(p.dx, p.dy) : swirl.lineTo(p.dx, p.dy);
    }
    line(swirl, alpha(darken(c, 0.16), 0.55), r * 0.13);
    gloss(at + Offset(-r * 0.3, -r * 0.34), r * 0.24, r * 0.13, 0.8);
  }

  /// A thread of honey or sauce across the dish; [food] is null for the dish's
  /// own gravy.
  void drizzle(Offset center, double width, double height, Color c, double thickness, {required String? food}) {
    if (food != null) ate(food);
    final path = Path();
    final turn = rnd.range(-0.5, 0.5);
    for (var i = 0; i <= 5; i++) {
      final x = -width / 2 + width * i / 5;
      final y = (i.isEven ? -1 : 1) * height / 2 * rnd.range(0.6, 1);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        final px = -width / 2 + width * (i - 0.5) / 5;
        path.quadraticBezierTo(px + width / 14, y * 1.25, x, y);
      }
    }
    final p = placed(path, center, turn);
    line(p.shift(const Offset(1, 1.6)), const Color(0x2A3B1D0C), thickness);
    line(p, alpha(c, 0.92), thickness);
    if (!compact) line(p.shift(const Offset(-0.5, -0.8)), alpha(lighten(c, 0.6), 0.7), thickness * 0.3);
  }
}
