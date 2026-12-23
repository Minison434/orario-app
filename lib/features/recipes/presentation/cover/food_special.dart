import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'cover_spec.dart';
import 'food_common.dart';
import 'food_liquid.dart';
import 'food_mains.dart';
import 'paint_kit.dart';
import 'piece_painters.dart';

const darkLentils = [Color(0xFF5E4A20), Color(0xFF7A5A28), Color(0xFF42331A)];
const redLentils = [Color(0xFFF0A34C), Color(0xFFA8521C), Color(0xFFD9752F)];

/// Dishes that would be mistaken for something else if drawn the common way.
extension SpecialFood on Brush {
  /// Moves a point of a round scatter of [radius] into a rounded rectangle.
  Offset inside(Offset p, double radius, double halfW, double halfH) {
    final d = p.distance;
    if (d == 0) return p;
    // Stretched towards the corners, never past the walls.
    final k = math.min(1.22, d / math.max(p.dx.abs(), p.dy.abs()));
    return Offset((p.dx / radius * k).clamp(-1.0, 1.0) * halfW, (p.dy / radius * k).clamp(-1.0, 1.0) * halfH);
  }

  void _shred(Offset at, double len, double width, Color c, double angle) {
    final path = Path()
      ..moveTo(-len, 0)
      ..cubicTo(-len * 0.3, -len * rnd.range(0.2, 0.7), len * 0.3, len * rnd.range(-0.3, 0.6), len, rnd.range(-0.3, 0.3) * len);
    final p = placed(path, at, angle);
    line(p.shift(const Offset(1.4, 2.2)), const Color(0x55425218), width);
    line(p, darken(c, 0.2), width);
    line(p.shift(const Offset(-0.4, -0.6)), c, width * 0.66);
  }

  /// A mound of thin cabbage shreds with a few carrot strips.
  void shreddedSalad(CoverSpec s, double r) {
    mound(Offset.zero, r * 0.82, const Color(0xFFBDD07E), lift: 5);
    const tones = [Color(0xFFF7F9E6), Color(0xFFE3EDB8), Color(0xFFCFE09A), Color(0xFFFDFDF2)];
    final width = count(4, 7).toDouble();
    ate('cabbage');
    var i = 0;
    for (final p in scatter(count(130, 30), r * 0.74, jitter: 0.04)) {
      _shred(p, count(15, 19).toDouble(), width, tones[i++ % tones.length], rnd.angle());
    }
    if (s.backs('carrot')) {
      ate('carrot');
      for (final p in scatter(count(12, 6), r * 0.66)) {
        _shred(p, count(12, 17).toDouble(), count(4, 7).toDouble(), const Color(0xFFF08A26), rnd.angle());
      }
    }
    final at = [
      if (s.has(Garnish.dill)) ...[const Offset(-14, -18), const Offset(24, 12), if (!compact) const Offset(-22, 30)],
    ];
    for (final p in at) {
      dillSprig(p, count(15, 21).toDouble(), rnd.angle());
    }
  }

  /// A thick vegetable spread with spoon ridges.
  void vegetableSpread(CoverSpec s, double r) {
    final eggplant = s.pieces.any((p) => p.id == 'eggplant');
    final c = eggplant ? const Color(0xFF8A7038) : const Color(0xFFD8922A);
    stain(Offset.zero, r, darken(c, 0.2), 0.9);
    solid(blob(Offset.zero, r * 0.93, wobble: 0.07, n: 17), c, lift: 3, edge: false, light: 0.18, shade: 0.2);
    // Red and orange crumbs only when there is something of that colour.
    final bits = eggplant
        ? [
            const Color(0xFF3F2A22),
            const Color(0xFF5B3A34),
            const Color(0xFFB9A25E),
            const Color(0xFF6B7030),
            if (s.backs('red_sauce') || s.backs('bell_pepper')) const Color(0xFFB4452A),
          ]
        : [
            const Color(0xFFF0B446),
            const Color(0xFFB8641A),
            if (s.backs('carrot')) const Color(0xFFE8741E),
            const Color(0xFFF6D27A),
            const Color(0xFF9A8A2A),
          ];
    var i = 0;
    for (final p in scatter(count(95, 20), r * 0.82, jitter: 0.06)) {
      final size = rnd.range(3, 6.5) * (compact ? 1.6 : 1);
      solid(blob(p, size, ry: size * 0.75, wobble: 0.3, n: 6, angle: rnd.angle()), bits[i++ % bits.length],
          lift: 1.4, edge: false, light: 0.2);
    }
    for (var k = 0; k < 3; k++) {
      final ridge = Path()
        ..addArc(Rect.fromCircle(center: Offset(k * 7 - 6, k * 5 - 4), radius: r * (0.64 - k * 0.2)), 2.5 + k * 1.9, 2.4);
      line(ridge.shift(const Offset(2.5, 3.5)), alpha(darken(c, 0.45), 0.7), r * 0.09);
      line(ridge, alpha(lighten(c, 0.3), 0.9), r * 0.07);
    }
    for (final p in scatter(count(7, 3), r * 0.6)) {
      gloss(p, 4, 2, 0.5);
    }
    herbs(s, [const Offset(8, -6), if (!compact) const Offset(-26, 24)], 12);
  }

  /// Grated and melted cheese on the folded omelette.
  void cheeseTop(double r) {
    const melt = Color(0xFFFFEDB0);
    for (final p in scatter(count(6, 3), r * 0.34, center: const Offset(-4, -12))) {
      final size = count(13, 18).toDouble();
      solid(blob(p, size, ry: size * 0.75, wobble: 0.3, n: 9, angle: rnd.angle()), melt, lift: 1.6, edge: false, light: 0.4);
      gloss(p + const Offset(-4, -4), 5, 3, 0.7);
    }
    for (final p in scatter(count(38, 12), r * 0.52, center: const Offset(-4, -12))) {
      final a = rnd.angle(), len = count(8, 13).toDouble();
      final shred = placed(Path()..moveTo(-len, 0)..quadraticBezierTo(0, rnd.range(-5, 5), len, 0), p, a);
      line(shred.shift(const Offset(1, 2)), const Color(0x669A5208), count(3, 5).toDouble());
      line(shred, rnd.next() > 0.4 ? const Color(0xFFFFF6CC) : const Color(0xFFFFD45A), count(3, 5).toDouble());
    }
  }

  /// Pale cheese balls, some rolled in dill and some in crumbs.
  void cheeseBalls(CoverSpec s, double r) {
    final size = count(21, 29).toDouble();
    final places = compact
        ? const [Offset(-25, -20), Offset(27, -12), Offset(-2, 27)]
        : const [Offset(-27, -36), Offset(19, -34), Offset(-44, 4), Offset(0, 0), Offset(43, -1), Offset(-22, 38), Offset(24, 34)];
    for (var i = 0; i < places.length; i++) {
      final p = places[i];
      drop(circlePath(size, p), 7, 0.3);
      solid(circlePath(size, p), const Color(0xFFF7E3A0), lift: 0, light: 0.6, shade: 0.24);
      final dill = i.isOdd && s.has(Garnish.dill);
      if (dill) ate('dill');
      ate('cheese');
      // Bare cheese unless there is something to roll it in.
      final crumbed = s.backs('breadcrumbs');
      if (!dill && crumbed) ate('breadcrumbs');
      for (final q in scatter(dill || crumbed ? count(34, 9) : 0, size * 0.86, center: p, jitter: 0.08)) {
        if (dill) {
          final a = rnd.angle();
          line(Path()..moveTo(q.dx, q.dy)..lineTo((q + polar(a, count(4, 6).toDouble())).dx, (q + polar(a, count(4, 6).toDouble())).dy),
              const Color(0xFF4F7F30), count(2, 3).toDouble());
        } else {
          oval(q, rnd.range(1.4, 2.8), rnd.range(1, 2), const Color(0xCCD59A34), rnd.angle());
        }
      }
      gloss(p + Offset(-size * 0.36, -size * 0.4), size * 0.24, size * 0.15, 0.5);
    }
    if (!compact && s.has(Garnish.dill)) dillSprig(const Offset(46, 40), 17, -0.7);
  }

  /// Round zucchini slices in golden batter.
  void batteredZucchini(CoverSpec s, double r) {
    final places = compact
        ? const [Offset(-27, -23), Offset(29, -9), Offset(-13, 31)]
        : const [Offset(-30, -33), Offset(24, -37), Offset(-41, 17), Offset(9, 2), Offset(43, 15), Offset(-9, 40)];
    final size = count(27, 34).toDouble();
    ate('zucchini');
    for (final at in places) {
      final batter = blob(at, size, wobble: 0.09, n: 15);
      drop(batter, 6, 0.3);
      solid(batter, const Color(0xFFE9A938), lift: 0, light: 0.35, shade: 0.2);
      solid(circlePath(size * 0.76, at), const Color(0xFF3F6B24), lift: 0, edge: false, light: 0.2);
      solid(circlePath(size * 0.62, at), const Color(0xFFEDEBB0), lift: 0, edge: false, light: 0.3, shade: 0.08);
      final turn = rnd.angle();
      for (var i = 0; i < 6; i++) {
        final a = turn + i * math.pi / 3;
        oval(at + polar(a, size * 0.28), size * 0.1, size * 0.055, const Color(0xFFC4B260), a);
      }
      // Patches of batter over the slice.
      for (final p in scatter(count(3, 1), size * 0.6, center: at)) {
        stain(p, size * 0.34, const Color(0xFFD98E1E), 0.75);
      }
    }
    herbs(s, [const Offset(-6, -10), const Offset(34, 36)], 12);
  }

  /// Seven florets heaped tightly.
  void cauliflowerMound(double r, {required bool golden}) {
    const cream = Color(0xFFF7F0DA);
    stain(Offset(r * 0.08, r * 0.12), r * 1.02, const Color(0xFF3B1D0C), 0.3);
    final turn = rnd.angle();
    for (var i = 0; i < 6; i++) {
      cauliflowerHead(polar(turn + i * math.pi / 3, r * rnd.range(0.48, 0.55)), r * rnd.range(0.36, 0.42), cream,
          golden: golden);
    }
    cauliflowerHead(Offset(-r * 0.03, -r * 0.05), r * 0.44, cream, golden: golden);
  }

  void batteredCauliflower(CoverSpec s, double r) {
    cauliflowerMound(r, golden: true);
    herbs(s, [const Offset(46, 6)], 12);
  }

  /// One big Japanese cabbage pancake with two sauces.
  void okonomiyaki(CoverSpec s, double r) {
    final size = r * 0.98;
    final disc = blob(Offset.zero, size, wobble: 0.035, n: 16);
    drop(disc.shift(const Offset(0, 4)), 5, 0.3);
    fill(disc.shift(const Offset(2, 6)), const Color(0xFF9A5A18));
    solid(disc, const Color(0xFFE4A640), lift: 0, light: 0.3, shade: 0.22);
    if (s.backs('cabbage')) ate('cabbage');
    for (final p in scatter(s.backs('cabbage') ? count(46, 14) : 0, size * 0.9)) {
      _shred(p, count(7, 10).toDouble(), count(3, 4).toDouble(), const Color(0xFFD7DC8C), rnd.angle());
    }
    // Dark sauce brushed over the middle.
    solid(blob(Offset.zero, size * 0.72, wobble: 0.1, n: 14), const Color(0xFF7A3414), lift: 0, edge: false, light: 0.2);
    gloss(Offset(-size * 0.3, -size * 0.34), size * 0.2, size * 0.09, 0.45);
    Path zigzag(double step) {
      final path = Path()..moveTo(-size * 0.74, -step);
      var i = 0;
      for (var x = -size * 0.6; x <= size * 0.75; x += step, i++) {
        final reach = math.sqrt(math.max(0, size * size * 0.62 - x * x));
        path.quadraticBezierTo(x - step * 0.5, i.isEven ? reach * 1.05 : -reach * 1.05, x, i.isEven ? reach * 0.7 : -reach * 0.7);
      }
      return path;
    }

    if (s.backs('mayonnaise')) {
      ate('mayonnaise');
      final mayo = placed(zigzag(compact ? 30 : 17), Offset.zero, -0.5);
      line(mayo.shift(const Offset(1.4, 2.4)), const Color(0x66200A02), count(4, 6).toDouble());
      line(mayo, const Color(0xFFFFF6DC), count(4, 6).toDouble());
    }
    for (final p in scatter(s.has(Garnish.springOnion) ? count(15, 6) : 0, size * 0.6)) {
      ate('spring_onion');
      final a = count(5, 8).toDouble();
      line(circlePath(a, p), const Color(0xFF2F5C1C), count(5, 7).toDouble());
      line(circlePath(a, p), const Color(0xFF8CC24A), count(3, 4).toDouble());
    }
  }

  /// A lazy dumpling: a slantwise cut piece of cheese dough.
  void lazyPiece(Offset at, double s, double angle) {
    final top = Path()
      ..moveTo(-s * 0.62, -s * 0.6)
      ..lineTo(s * 0.98, -s * 0.6)
      ..quadraticBezierTo(s * 1.16, -s * 0.56, s * 1.04, -s * 0.38)
      ..lineTo(s * 0.62, s * 0.52)
      ..quadraticBezierTo(s * 0.56, s * 0.62, s * 0.4, s * 0.6)
      ..lineTo(-s * 0.98, s * 0.6)
      ..quadraticBezierTo(-s * 1.16, s * 0.56, -s * 1.04, s * 0.38)
      ..close();
    final shape = placed(top, at, angle);
    drop(shape.shift(const Offset(0, 6)), 6, 0.3);
    // The cut side shows how thick it is.
    final side = shape.shift(const Offset(2, 8));
    solid(side, const Color(0xFFC08A34), lift: 0, edge: false);
    line(side, const Color(0xFF8A5A1C), compact ? 2.4 : 1.4);
    solid(shape, const Color(0xFFF4D272), lift: 0, edge: false, light: 0.45, shade: 0.16);
    line(shape, const Color(0xFF9C6820), compact ? 3 : 1.8);
    // A dimple pressed with a finger and the grain of the curd.
    oval(at, s * 0.34, s * 0.2, const Color(0x66B07A28), angle);
    oval(at + const Offset(1.5, 2), s * 0.24, s * 0.12, const Color(0x99FFF1BC), angle);
    if (!compact) {
      for (final p in scatter(9, s * 0.56, center: at)) {
        dot(p, rnd.range(1, 2.4), rnd.next() > 0.5 ? const Color(0xCCFFF8DE) : const Color(0x88B8832E));
      }
    }
    gloss(at + Offset(-s * 0.4, -s * 0.3), s * 0.24, s * 0.1, 0.6);
  }

  /// Golden bits and short half rings of fried onion.
  void friedOnion(Offset at, double radius) {
    ate('onion');
    const tones = [Color(0xFFC9801A), Color(0xFFE8A82C), Color(0xFF9A5610)];
    var i = 0;
    for (final p in scatter(count(34, 9), radius, center: at, jitter: 0.14)) {
      final c = tones[i++ % tones.length];
      final size = count(4, 7).toDouble();
      if (i % 3 == 0) {
        final arc = placed(Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: size), 0, 2.4), p, rnd.angle());
        line(arc.shift(const Offset(1, 1.6)), const Color(0x555A2E06), size * 0.6);
        line(arc, c, size * 0.6);
      } else {
        solid(blob(p, size * 0.7, ry: size * 0.5, wobble: 0.3, n: 6, angle: rnd.angle()), c, lift: 1.4, edge: false, light: 0.3);
      }
    }
  }

  /// Long golden half rings on top, seen from afar.
  void friedOnionRings(Offset at, double radius) {
    ate('onion');
    var i = 0;
    for (final p in scatter(count(11, 4), radius, center: at, jitter: 0.1)) {
      final size = count(9, 14).toDouble(), width = count(4, 7).toDouble();
      final arc = placed(Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: size), 0, 2.7), p, rnd.angle());
      line(arc.shift(const Offset(1.2, 2)), const Color(0x665A2E06), width);
      line(arc, i++ % 2 == 0 ? const Color(0xFFF0A828) : const Color(0xFFC46E12), width);
      line(arc.shift(const Offset(-0.6, -0.8)), const Color(0xAAFFE08A), width * 0.3);
    }
  }

  /// Cabbage leaf rolls with veins and a folded end, in tomato sauce.
  void cabbageRolls(Size area, Color sauce) {
    final cols = 2, rows = compact ? 2 : 3;
    for (var y = 0; y < rows; y++) {
      for (var x = 0; x < cols; x++) {
        final at = Offset(
          -area.width + (x + 0.5) * 2 * area.width / cols + rnd.range(-3, 3),
          -area.height + (y + 0.5) * 2 * area.height / rows + rnd.range(-2, 2),
        );
        final w = area.width / cols * 0.84, h = area.height / rows * (compact ? 0.78 : 0.86);
        final a = -0.1 + rnd.range(-0.07, 0.07);
        Path line0(double x1, double y1, double cx, double cy, double x2, double y2) =>
            placed(Path()..moveTo(x1 * w, y1 * h)..quadraticBezierTo(cx * w, cy * h, x2 * w, y2 * h), at, a);
        final roll = placed(Path()..addRRect(RRect.fromLTRBR(-w, -h, w, h, Radius.elliptical(h * 0.9, h * 0.9))), at, a);
        drop(roll, 8, 0.36);
        solid(roll, const Color(0xFFB7C766), lift: 0, edge: false, light: 0.5, shade: 0.3);
        line(roll, const Color(0xFF66762A), compact ? 3 : 2);
        final vein = compact ? 4.0 : 2.6;
        const pale = Color(0xFFF2F5C4);
        line(line0(-0.88, 0.3, -0.1, -0.1, 0.62, -0.34), pale, vein * 1.4);
        for (final k in const [-0.5, -0.12, 0.26]) {
          line(line0(k, 0.08, k + 0.16, -0.4, k + 0.4, -0.74), pale, vein * 0.8);
          line(line0(k - 0.04, 0.12, k + 0.2, 0.3, k + 0.26, 0.72), pale, vein * 0.8);
        }
        // The end of the leaf folded over.
        line(line0(0.56, -0.96, 0.22, 0, 0.58, 0.96), const Color(0xFF66762A), compact ? 3.4 : 2.4);
        line(line0(0.66, -0.9, 0.34, 0, 0.68, 0.9), const Color(0xCCEFF2B8), compact ? 3 : 2);
        stain(at + Offset(rnd.range(-0.4, 0.4) * w, h * 0.7), h * 0.8, sauce, 0.7);
      }
    }
  }

  /// A square of a layered dessert: cocoa on top, layers on the sides.
  void layeredDessert(CoverSpec s) {
    const cream = Color(0xFFFBF1D6), biscuit = Color(0xFFC98E46);
    const top = Rect.fromLTRB(-46, -46, 40, 16);
    const height = 36.0, skew = 12.0;
    Path quad(List<Offset> p) => Path()..addPolygon(p, true);
    final front = quad([top.bottomLeft, top.bottomRight, top.bottomRight + const Offset(0, height), top.bottomLeft + const Offset(0, height)]);
    final side = quad([top.topRight, top.topRight + const Offset(skew, skew), top.bottomRight + const Offset(skew, height), top.bottomRight + const Offset(0, height), top.bottomRight]);
    drop(Path.from(front)..addRect(top), 9, 0.3);
    void layers(Path face, double shade) {
      final box = face.getBounds();
      canvas.save();
      canvas.clipPath(face);
      fill(face, darken(cream, shade));
      for (final dy in const [7.0, 23.0]) {
        final y = top.bottom + dy;
        final band = Path()..moveTo(box.left, y);
        for (var x = box.left; x <= box.right + 8; x += 8) {
          band.lineTo(x, y + rnd.range(-1.5, 1.5));
        }
        line(band, darken(biscuit, shade), 8);
        for (var x = box.left + 4; x < box.right; x += 11) {
          dot(Offset(x, y + rnd.range(-1.5, 1.5)), 1.6, darken(cream, 0.2 + shade));
        }
      }
      canvas.restore();
      line(face, const Color(0xAA8A5A2A), 1.4);
    }

    layers(side, 0.22);
    layers(front, 0.04);
    final lid = Path()..addRRect(RRect.fromRectAndRadius(top, const Radius.circular(5)));
    final cocoa = s.backs('cocoa');
    if (cocoa) ate('cocoa');
    solid(lid, cocoa ? const Color(0xFF7C4526) : const Color(0xFFF3E2BC), lift: 0, edge: false, light: 0.2);
    line(lid, const Color(0xFFF6E6C0), compact ? 4 : 3);
    for (var i = 0; cocoa && i < count(150, 24); i++) {
      final p = Offset(rnd.range(top.left + 4, top.right - 4), rnd.range(top.top + 4, top.bottom - 4));
      dot(p, rnd.range(0.8, count(2, 3).toDouble()), rnd.next() > 0.5 ? const Color(0xCCA9683C) : const Color(0xCC4A2410));
    }
    if (s.backs('frozen_berries')) {
      berry(const Offset(10, -20), count(8, 11).toDouble(), const Color(0xFFB5283C), food: 'frozen_berries');
    }
    // Cocoa dusted on the plate.
    if (!compact && cocoa) {
      for (final p in scatter(26, 70)) {
        if (p.dy > 56 || p.dx.abs() > 56) dot(p, rnd.range(0.8, 1.8), const Color(0xAA6A3A22));
      }
    }
  }

  /// A chocolate cake risen over the rim of the mug.
  void mugCake(CoverSpec s, double body) {
    if (s.has(Garnish.cocoa)) ate('cocoa');
    final cake = s.has(Garnish.cocoa) ? const Color(0xFF6B341B) : const Color(0xFFD99A45);
    final dome = blob(const Offset(-3, -4), body * 0.9, wobble: 0.1, n: 13);
    drop(dome, 7, 0.4);
    solid(dome, darken(cake, 0.15), lift: 0, edge: false, light: 0.15, shade: 0.3);
    canvas.save();
    canvas.clipPath(dome);
    // The risen top: lumps lit from the upper left.
    for (final p in [const Offset(-8, -10), ...scatter(count(6, 3), body * 0.5, center: const Offset(-3, -4))]) {
      final size = rnd.range(0.3, 0.44) * body;
      solid(blob(p, size, wobble: 0.14, n: 11), cake, lift: 3, edge: false, light: 0.22, shade: 0.22);
    }
    stain(const Offset(-24, -26), body * 0.5, lighten(cake, 0.32), 0.8);
    for (final p in scatter(count(90, 14), body * 0.82)) {
      dot(p, rnd.range(1, count(3, 4).toDouble()), rnd.next() > 0.5 ? alpha(darken(cake, 0.5), 0.8) : alpha(lighten(cake, 0.3), 0.7));
    }
    canvas.restore();
    final crack = Path()
      ..moveTo(-42, 6)
      ..lineTo(-20, -6)
      ..lineTo(-4, 6)
      ..lineTo(16, -12)
      ..lineTo(38, -10);
    final branch = Path()
      ..moveTo(-4, 6)
      ..lineTo(2, 30);
    for (final path in [crack, branch]) {
      line(path.shift(const Offset(1.5, 2.5)), alpha(lighten(cake, 0.35), 0.8), compact ? 5 : 3);
      line(path, darken(cake, 0.6), compact ? 6 : 4);
    }
  }

  // ---- lentils and eggs in sauce -------------------------------------------

  /// Flat round grains, big enough to be told from rice.
  void lentilGrains(Offset center, double radius, int n, List<Color> tones) {
    ate('lentils');
    var i = 0;
    for (final p in scatter(n, radius, center: center, jitter: 0.07)) {
      final a = rnd.angle(), size = count(5, 8).toDouble();
      final c = tones[i++ % tones.length];
      oval(p + const Offset(1.2, 1.8), size, size * 0.78, const Color(0x553B1D0C), a);
      oval(p, size, size * 0.78, c, a);
      oval(p + const Offset(-1.2, -1.4), size * 0.45, size * 0.3, lighten(c, 0.28), a);
    }
  }

  /// A ladle of red lentil sauce over one side of the rice.
  void redLentilSauce(double r) {
    const c = Color(0xFFD97426);
    const at = Offset(14, 12);
    final pool = blob(at, r * 0.66, wobble: 0.09, n: 15);
    drop(pool, 3, 0.25);
    solid(pool, c, lift: 0, edge: false, light: 0.2, shade: 0.18);
    lentilGrains(at, r * 0.54, count(34, 9), redLentils);
    gloss(at + Offset(-r * 0.28, -r * 0.3), 11, 5, 0.45);
  }

  /// Eggs poached in a red sauce that fills the pan.
  void shakshuka(CoverSpec s, double r) {
    if (s.backs('red_sauce')) ate('red_sauce');
    liquid(r * 1.04, const Color(0xFFC2331C));
    for (final p in scatter(count(12, 5), r * 0.8)) {
      stain(p, rnd.range(10, 18), rnd.next() > 0.5 ? const Color(0xFFE05A26) : const Color(0xFF8E1C0E), 0.7);
    }
    var i = 0;
    for (final p in scatter(count(15, 6), r * 0.82)) {
      if (i.isEven && s.backs('bell_pepper')) {
        ate('bell_pepper');
        strip(p, count(15, 20).toDouble(), count(8, 12).toDouble(),
            i % 4 == 0 ? const Color(0xFFF2A324) : const Color(0xFFE8531F), rnd.angle());
      } else if (s.backs('tomato')) {
        wedge(p, count(10, 14).toDouble(), const Color(0xFFE0482C), const Color(0xFF9E2014), rnd.angle(), food: 'tomato');
      }
      i++;
    }
    final eggs = compact
        ? const [Offset(-27, -20), Offset(27, 18)]
        : const [Offset(-32, -22), Offset(32, -12), Offset(-4, 36)];
    for (final at in eggs) {
      friedEgg(at, r * (compact ? 0.4 : 0.3));
    }
    for (final p in scatter(count(8, 2), r * 0.7)) {
      gloss(p, 3.4, 1.6, 0.4);
    }
    herbs(s, [const Offset(2, -44), const Offset(-44, 22), if (!compact) const Offset(36, 34)], 12);
    liquidEdge(r * 1.04, shine: false);
  }

  // ---- sweets --------------------------------------------------------------

  void chocolatePudding(CoverSpec s, double r) {
    if (s.backs('cocoa')) ate('cocoa');
    liquid(r, const Color(0xFF5A2A14));
    // The smooth waves a spoon leaves.
    for (var i = 0; i < 2; i++) {
      final wave = Path()
        ..addArc(Rect.fromCircle(center: Offset(4.0 * i, 3.0 * i), radius: r * (0.58 - i * 0.28)), 2.6 + i * 2.4, 3.2);
      line(wave.shift(const Offset(2, 3)), const Color(0x66200A02), r * 0.1);
      line(wave, const Color(0xCC8A4A2A), r * 0.075);
    }
    gloss(Offset(-r * 0.4, -r * 0.42), r * 0.2, r * 0.09, 0.45);
    gloss(Offset(-r * 0.14, -r * 0.56), r * 0.07, r * 0.045, 0.4);
    liquidEdge(r);
  }

  /// A clear thick drink of berries: dark, glossy, a few whole ones.
  void kissel(CoverSpec s, double r) {
    final apple = !s.backs('frozen_berries') && !s.backs('jam');
    ate(s.backs('frozen_berries') ? 'frozen_berries' : (s.backs('jam') ? 'jam' : 'apple'));
    liquid(r, apple ? const Color(0xFFD9962E) : const Color(0xFF7E1440));
    stain(Offset(r * 0.2, r * 0.24), r * 0.6, apple ? const Color(0xFFF2C050) : const Color(0xFFB62456), 0.75);
    if (s.backs('frozen_berries')) {
      for (final p in const [Offset(14, -10), Offset(30, 8), Offset(8, 14)]) {
        stain(p + const Offset(2, 4), 17, const Color(0xFF30041A), 0.7);
        berry(p, count(8, 12).toDouble(), const Color(0xFF64102F), food: 'frozen_berries');
      }
    }
    final sheen = Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: r * 0.68), 3.35, 1.3);
    line(sheen, const Color(0x77FFE4EC), r * 0.09);
    gloss(Offset(-r * 0.22, r * 0.05), r * 0.07, r * 0.045, 0.6);
    liquidEdge(r);
  }

  /// Scoops in the colour of the berries, banana slices between them.
  void sorbet(CoverSpec s, double r) {
    final flavour = s.backs('frozen_berries')
        ? 'frozen_berries'
        : (s.backs('cocoa') ? 'cocoa' : (s.backs('banana') ? 'banana' : null));
    if (flavour != null) ate(flavour);
    final tones = switch (flavour) {
      'frozen_berries' => const [Color(0xFFA92E66), Color(0xFFC24A78), Color(0xFF8C2458)],
      'cocoa' => const [Color(0xFF6B341B), Color(0xFF7E4424), Color(0xFF572812)],
      'banana' => const [Color(0xFFF3DC8A), Color(0xFFF7E6A6), Color(0xFFEBCF74)],
      _ => [s.base, lighten(s.base, 0.15), darken(s.base, 0.1)],
    };
    if (s.backs('banana')) {
      for (final p in const [Offset(46, 34), Offset(-50, 30), Offset(4, -52)]) {
        slice(p, count(16, 20).toDouble(), const Color(0xFFF5E2A2), const Color(0xFFE3C572), 'banana');
      }
    }
    final size = r * (compact ? 0.46 : 0.42);
    const places = [Offset(-28, -16), Offset(30, -12), Offset(0, 28)];
    for (var i = 0; i < places.length; i++) {
      final at = places[i];
      // The ragged skirt the spoon leaves under a scoop.
      final skirt = blob(at + const Offset(0, 4), size * 1.02, ry: size * 0.96, wobble: 0.06, n: 22);
      drop(skirt, 6, 0.3);
      solid(skirt, darken(tones[i], 0.1), lift: 0, edge: false);
      solid(circlePath(size * 0.9, at - const Offset(0, 2)), tones[i], lift: 0, edge: false, light: 0.3, shade: 0.28);
      for (final p in scatter(count(16, 3), size * 0.7, center: at)) {
        dot(p, rnd.range(1.4, 2.8), alpha(lighten(tones[i], 0.45), 0.75));
      }
      // The curl the spoon drew over the top.
      final curl = Path()..addArc(Rect.fromCircle(center: at, radius: size * 0.54), 2.2 + i * 0.7, 3.1);
      line(curl.shift(const Offset(1.4, 2.4)), alpha(darken(tones[i], 0.4), 0.55), size * 0.13);
      line(curl, alpha(lighten(tones[i], 0.3), 0.9), size * 0.1);
      gloss(at + Offset(-size * 0.34, -size * 0.4), size * 0.22, size * 0.12, 0.4);
    }
    if (flavour == 'frozen_berries') {
      berry(const Offset(-30, -22), count(8, 11).toDouble(), const Color(0xFF5C1438), food: 'frozen_berries');
      berry(const Offset(34, -18), count(7, 10).toDouble(), const Color(0xFF3F2C66), food: 'frozen_berries');
    }
  }

  /// Grains of curd: small lumps, lit from the upper left.
  void curdCrumbs(Offset at, double radius) {
    ate('cottage_cheese');
    solid(blob(at, radius, wobble: 0.1, n: 14), const Color(0xFFE6D5AC), lift: 2, edge: false);
    final size = math.max(radius * 0.1, count(4, 7).toDouble());
    var i = 0;
    for (final p in scatter((radius * radius / (size * size) * 1.1).round(), radius * 0.84, center: at)) {
      solid(blob(p, size * rnd.range(0.85, 1.25), wobble: 0.25, n: 6),
          i++ % 3 == 0 ? const Color(0xFFF6ECCD) : const Color(0xFFFFFBEC),
          lift: 1.4, edge: false, light: 0.3, shade: 0.12);
    }
  }

  /// Curd in a bowl with its fruit, nuts and honey in their own places.
  void curdBowl(CoverSpec s, double r) {
    curdCrumbs(Offset.zero, r * 0.86);
    if (s.backs('banana')) {
      for (var i = 0; i < count(5, 3); i++) {
        final a = 2.5 + i * count(46, 80) / 100;
        slice(polar(a, r * 0.46), count(15, 20).toDouble(), const Color(0xFFF5D978), const Color(0xFFD9B34E), 'banana');
      }
    }
    if (s.backs('apple')) {
      for (var i = 0; i < 3; i++) {
        wedge(Offset(-30.0 + i * 18, -30), 17, const Color(0xFFF6E3B0), const Color(0xFFC0412F), -0.4 + i * 0.4,
            food: 'apple');
      }
    }
    if (s.backs('frozen_berries')) {
      const tones = [Color(0xFF8B2350), Color(0xFF47356B), Color(0xFFB5283C)];
      var i = 0;
      for (final p in scatter(count(9, 4), r * 0.3, center: const Offset(22, 16))) {
        berry(p, count(8, 12).toDouble(), tones[i++ % tones.length], food: 'frozen_berries');
      }
    }
    if (s.has(Garnish.nuts)) {
      for (final p in const [Offset(-12, 8), Offset(34, -24), Offset(-4, 44)]) {
        walnut(p, count(9, 13).toDouble(), rnd.angle());
      }
    }
    if (s.has(Garnish.raisins)) {
      for (final p in scatter(count(7, 3), r * 0.5)) {
        berry(p, count(5, 8).toDouble(), const Color(0xFF5B3224), food: 'raisins');
      }
    }
    if (s.has(Garnish.honey)) {
      drizzle(const Offset(-4, -4), r * 1.2, r * 0.45, const Color(0xFFD38E12), count(4, 6).toDouble(), food: 'honey');
    }
  }

  /// Dark rolled sweets on a plate.
  void sweetBalls(CoverSpec s, double r) {
    final cocoa = s.backs('cocoa');
    final size = count(20, 29).toDouble();
    final places = compact
        ? const [Offset(-28, -20), Offset(30, -12), Offset(-4, 28)]
        : const [Offset(-23, -38), Offset(23, -34), Offset(-42, 2), Offset(1, 2), Offset(43, 6), Offset(-20, 41), Offset(24, 38)];
    final filling = [
      if (s.backs('raisins')) 'raisins',
      if (s.backs('walnuts')) 'walnuts',
    ];
    for (final p in places) {
      if (cocoa) ate('cocoa');
      for (final food in filling) {
        ate(food);
      }
      final base = cocoa ? const Color(0xFF55291A) : const Color(0xFF7A4A28);
      drop(circlePath(size, p), 7, 0.3);
      solid(circlePath(size, p), base, lift: 0, edge: false, light: 0.25, shade: 0.35);
      for (final q in scatter(count(22, 5), size * 0.84, center: p, jitter: 0.08)) {
        dot(q, rnd.range(1.2, 2.6), rnd.next() > 0.4 ? alpha(lighten(base, 0.28), 0.85) : alpha(darken(base, 0.45), 0.8));
      }
      gloss(p + Offset(-size * 0.36, -size * 0.4), size * 0.24, size * 0.14, 0.3);
    }
  }

  // ---- carrot and brownie --------------------------------------------------

  /// A heap of long thin carrot threads with red spice on them.
  void julienne(CoverSpec s, double r) {
    ate('carrot');
    mound(Offset.zero, r * 0.74, const Color(0xFFD9701C), lift: 4);
    const tones = [Color(0xFFF6932A), Color(0xFFFFAA3C), Color(0xFFE8761A), Color(0xFFFFBE58)];
    var i = 0;
    for (final p in scatter(count(105, 30), r * 0.64, jitter: 0.06)) {
      _shred(p, count(21, 25).toDouble(), count(3, 6).toDouble(), tones[i++ % tones.length], rnd.angle());
    }
    if (s.backs('spice_flecks')) {
      ate('spice_flecks');
      for (final p in scatter(count(26, 7), r * 0.66)) {
        oval(p, count(2, 4).toDouble(), count(1, 2) + 0.6, const Color(0xFFB0240E), rnd.angle());
      }
    }
    herbs(s, [const Offset(-8, -12), const Offset(24, 20)], 12);
  }

  /// Flat dark squares on the board.
  void brownie(CoverSpec s, Size area) {
    final places = compact
        ? const [Offset(-33, -24), Offset(33, -10), Offset(-10, 35)]
        : const [Offset(-62, -28), Offset(0, -34), Offset(62, -24), Offset(-32, 31), Offset(33, 34)];
    final side = count(48, 58).toDouble();
    const dough = Color(0xFF4E2412);
    for (final at in places) {
      if (s.backs('cocoa')) ate('cocoa');
      final angle = rnd.range(-0.14, 0.14);
      Path square(Offset o) => placed(
          Path()..addRRect(RRect.fromLTRBR(-side / 2, -side / 2, side / 2, side / 2, const Radius.circular(6))), o, angle);
      drop(square(at + const Offset(0, 7)), 6, 0.3);
      // The cut side shows how thick the piece is.
      solid(square(at + const Offset(0, 7)), darken(dough, 0.3), lift: 0, edge: false);
      final top = square(at);
      solid(top, const Color(0xFF6A351B), lift: 0, edge: false, light: 0.18, shade: 0.22);
      for (var k = 0; k < count(3, 1); k++) {
        final from = at + Offset(rnd.range(-0.32, 0), rnd.range(-0.3, 0.3)) * side;
        final crack = Path()
          ..moveTo(from.dx, from.dy)
          ..relativeQuadraticBezierTo(side * 0.14, rnd.range(-7, 7), side * 0.3, rnd.range(-4, 4));
        line(crack, const Color(0xCC2E1206), count(2, 3).toDouble());
        line(crack.shift(const Offset(0, 2)), const Color(0x66C07A50), 1.4);
      }
      if (s.has(Garnish.nuts)) {
        walnut(at + Offset(rnd.range(-7, 7), rnd.range(-7, 7)), count(8, 12).toDouble(), rnd.angle());
      }
    }
  }
}
