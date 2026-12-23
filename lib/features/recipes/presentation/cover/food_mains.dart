import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'cover_spec.dart';
import 'food_common.dart';
import 'food_special.dart';
import 'ingredient_colors.dart';
import 'paint_kit.dart';
import 'piece_painters.dart';

/// Salads, eggs, pancakes and hot mains.
extension MainFood on Brush {
  // ---- salads --------------------------------------------------------------

  void choppedSalad(CoverSpec s, double r) {
    canvas.drawCircle(Offset.zero, r, Paint()..color = const Color(0x22A8782E));
    final veg = [
      for (final p in s.pieces)
        if (p.id != 'brynza' && p.id != 'feta' && p.id != 'cheese') p,
    ];
    final white = s.pieces.where((p) => p.id == 'brynza' || p.id == 'feta' || p.id == 'cheese').firstOrNull;
    var list = veg.isEmpty ? s.pieces : veg;
    final beet = list.where((p) => p.id == 'beet').firstOrNull;
    if (beet != null) {
      // Beet dyes the whole salad, and there is more of it than of anything else.
      CoverPiece dyed(CoverPiece p) => p.id == 'beet'
          ? CoverPiece(p.id, p.color, p.accent, PieceShape.cube)
          : CoverPiece(p.id, Color.lerp(p.color, beet.color, 0.45)!, p.accent, p.shape);
      final cubes = dyed(beet);
      list = [cubes, for (final p in list) if (p.id != 'beet' && p.id != 'walnuts') ...[dyed(p), cubes]];
    }
    if (list.isNotEmpty) {
      // Two layers: a darker bed and the bright top.
      if (!compact) {
        var i = 0;
        for (final p in scatter(16, r * 0.76)) {
          final v = list[i++ % list.length];
          piece(CoverPiece(v.id, darken(v.color, 0.12), v.accent, v.shape), p, 15);
        }
      }
      var i = 0;
      for (final p in scatter(count(22, 9), r * 0.79)) {
        final v = list[i++ % list.length];
        piece(v, p, count(15, 22).toDouble() * rnd.range(0.88, 1.12));
      }
    }
    if (white != null) {
      ate(white.id);
      for (final p in scatter(count(8, 3), r * 0.56)) {
        cube(p, count(12, 18).toDouble(), white.color, rnd.angle());
      }
    }
    if (s.has(Garnish.nuts)) {
      for (final p in scatter(count(6, 2), r * 0.5)) {
        walnut(p, count(9, 14).toDouble(), rnd.angle());
      }
    }
    herbs(s, [const Offset(-10, -14), const Offset(24, 22), if (!compact) const Offset(-32, 20)], 11);
  }

  void leafSalad(CoverSpec s, double r) {
    const green = [Color(0xFF86B23F), Color(0xFF5F9433), Color(0xFFA9C95A)];
    var i = 0;
    for (final p in scatter(s.backs('lettuce') ? count(13, 6) : 0, r * 0.68)) {
      leaf(p, count(28, 36).toDouble(), green[i++ % green.length], p.direction + rnd.range(-0.5, 0.5), food: 'lettuce');
    }
    final top = [
      for (final p in s.pieces)
        if (p.id != 'lettuce') p,
    ];
    if (top.isNotEmpty) {
      var j = 0;
      for (final p in scatter(count(16, 6), r * 0.62)) {
        final v = top[j++ % top.length];
        piece(v, p, count(12, 18).toDouble() * rnd.range(0.88, 1.12));
      }
    }
    if (!compact && s.backs('white_sauce')) {
      ate('white_sauce');
      for (final p in scatter(6, r * 0.5)) {
        stain(p, 10, const Color(0xFFF7ECC4), 0.9);
      }
    }
  }

  void layeredSalad(CoverSpec s, double r) {
    final ids = {for (final p in s.pieces) p.id};
    final top = ids.contains('beet')
        ? const Color(0xFF9C2A55)
        : (ids.contains('tuna') ? const Color(0xFFF6E8B0) : const Color(0xFFF2E6BC));
    mound(Offset.zero, r * 0.9, darken(top, 0.18), lift: 5);
    solid(blob(const Offset(-2, -3), r * 0.8, wobble: 0.05, n: 14), top, lift: 3, edge: false);
    if (ids.contains('beet')) {
      for (var i = 0; i < count(3, 2); i++) {
        final arc = Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: r * (0.6 - i * 0.18)), i * 2.1, 2.5);
        line(arc, const Color(0x99D4638A), 5);
      }
      if (s.backs('egg')) ate('egg');
      for (final p in scatter(s.backs('egg') ? count(60, 8) : 0, r * 0.34, center: const Offset(4, 0))) {
        dot(p, rnd.range(2, 4), rnd.next() > 0.3 ? const Color(0xFFF5C63C) : const Color(0xFFFBF3D8));
      }
    } else if (ids.contains('tuna')) {
      // Grated yolk on top.
      if (s.backs('egg')) ate('egg');
      for (final p in scatter(s.backs('egg') ? count(150, 18) : 0, r * 0.58)) {
        dot(p, rnd.range(2, count(4, 6).toDouble()), rnd.next() > 0.35 ? const Color(0xFFF4BE2C) : const Color(0xFFFBE59A));
      }
    } else {
      // Only the dice whose product the salad has.
      final dice = [
        for (final (food, c) in const [
          ('carrot', Color(0xFFE8822E)),
          ('peas', Color(0xFF7DA83C)),
          ('boiled_sausage', Color(0xFFE8A397)),
          ('potato', Color(0xFFF2D68A)),
          ('egg', Color(0xFFFBF5E2)),
        ])
          if (s.backs(food)) (food, c),
      ];
      var i = 0;
      for (final p in scatter(dice.isEmpty ? 0 : count(52, 12), r * 0.68)) {
        final (food, c) = dice[i % dice.length];
        if (food == 'peas') {
          pea(p, count(6, 9).toDouble(), c, food: food);
        } else {
          ate(food);
          cube(p, count(6, 10).toDouble(), c, rnd.angle());
        }
        i++;
      }
    }
    herbs(s, [const Offset(-6, -6), if (!compact) const Offset(22, 24)], 16);
  }

  // ---- eggs ----------------------------------------------------------------

  void omelette(CoverSpec s, double r) {
    final k = r / 82;
    // Folded in half: a straight soft fold below, a round edge above.
    if (s.backs('egg')) ate('egg');
    final body = Path()
      ..moveTo(-66 * k, 14 * k)
      ..cubicTo(-66 * k, -40 * k, -34 * k, -64 * k, 2 * k, -63 * k)
      ..cubicTo(42 * k, -62 * k, 68 * k, -34 * k, 68 * k, 12 * k)
      ..cubicTo(68 * k, 24 * k, 58 * k, 30 * k, 40 * k, 32 * k)
      ..cubicTo(14 * k, 38 * k, -20 * k, 38 * k, -48 * k, 34 * k)
      ..cubicTo(-62 * k, 32 * k, -66 * k, 26 * k, -66 * k, 14 * k)
      ..close();
    final shape = placed(body, const Offset(-3, 10), -0.32);
    final layer = placed(body, const Offset(1, 16), -0.32);
    // The lower half sticks out from under the fold.
    solid(layer, const Color(0xFFE9A825), lift: 5);
    final names = {for (final p in s.pieces) p.id};
    if (names.contains('cheese') || names.contains('brynza') || names.contains('mozzarella')) {
      final c = names.contains('brynza') ? const Color(0xFFFBF7EA) : const Color(0xFFFFE48C);
      ate(names.firstWhere(const {'cheese', 'brynza', 'mozzarella'}.contains));
      for (var i = 0; i < count(6, 4); i++) {
        final t = i / (count(6, 4) - 1);
        final o = Offset.lerp(const Offset(-44, 58), const Offset(62, 22), t)!;
        solid(blob(o, rnd.range(10, 15), ry: rnd.range(6, 10), wobble: 0.2, angle: -0.32), c, lift: 1.5, edge: false, light: 0.3);
        gloss(o + const Offset(-3, -3), 4, 2, 0.6);
      }
    }
    solid(shape.shift(const Offset(0, -3)), const Color(0xFFF6C443), lift: 2, light: 0.3, shade: 0.12);
    canvas.save();
    canvas.clipPath(shape.shift(const Offset(0, -3)));
    // Browned patches.
    for (final p in scatter(count(16, 5), r * 0.62, center: const Offset(-4, -12))) {
      stain(p, rnd.range(8, 17), const Color(0xFFC4761A), rnd.range(0.35, 0.65));
    }
    stain(const Offset(-24, -34), 34, const Color(0xFFFFE9A0), 0.9);
    canvas.restore();
    if (names.contains('cheese')) {
      ate('cheese');
      cheeseTop(r);
    }
    final crease = Path()
      ..moveTo(-52, 26)
      ..quadraticBezierTo(0, 34, 52, -10);
    line(crease, const Color(0x66A8620E), 2.2);
    line(crease.shift(const Offset(-1, -3)), const Color(0x88FFF0B0), 2.4);
    final filling = [
      for (final p in s.pieces)
        if (const {'tomato', 'bell_pepper', 'ham', 'sausages', 'brynza'}.contains(p.id)) p,
    ];
    if (filling.isNotEmpty) {
      var i = 0;
      for (final p in scatter(count(9, 4), r * 0.45, center: const Offset(-4, -10))) {
        piece(filling[i++ % filling.length], p, count(9, 13).toDouble());
      }
    }
    herbs(s, [const Offset(-8, -14), const Offset(20, -20), if (!compact) const Offset(-30, 4)], 11);
    if (filling.isEmpty && !compact && s.backs('tomato')) {
      wedge(const Offset(42, 46), 14, const Color(0xFFD9442F), const Color(0xFFB02A1C), -0.7, food: 'tomato', seeds: true);
    }
  }

  void friedEgg(Offset at, double r) {
    ate('egg');
    final white = blob(at, r, ry: r * 0.88, wobble: 0.17, n: 11, angle: rnd.angle());
    drop(white, 3);
    fill(white, const Color(0xFFD09443));
    canvas.save();
    canvas.clipPath(white);
    stain(at, r * 1.16, const Color(0xFFFDFAF0), 1);
    fill(blob(at, r * 0.82, wobble: 0.12), const Color(0xFFFDFAF0));
    stain(at + Offset(r * 0.1, r * 0.14), r * 0.66, const Color(0xFFE9E1CD), 0.8);
    canvas.restore();
    final y = at + Offset(rnd.range(-0.14, 0.14) * r, rnd.range(-0.14, 0.14) * r);
    solid(circlePath(r * 0.42, y), const Color(0xFFF4A71C), lift: 2.2, edge: false, light: 0.3, shade: 0.2);
    gloss(y + Offset(-r * 0.13, -r * 0.15), r * 0.13, r * 0.08, 0.75);
  }

  void friedEggs(CoverSpec s, double r) {
    final side = [
      for (final p in s.pieces)
        if (p.id != 'egg') p,
    ];
    if (s.variant == CoverVariant.saucy) {
      shakshuka(s, r);
      return;
    }
    friedEgg(const Offset(-28, -20), r * 0.46);
    friedEgg(const Offset(28, 6), r * 0.45);
    if (side.isNotEmpty) {
      final places = [const Offset(-30, 40), const Offset(30, -42), const Offset(6, 52), const Offset(-52, 18), const Offset(-4, 34)];
      for (var i = 0; i < count(5, 3); i++) {
        piece(side[i % side.length], places[i], count(14, 19).toDouble());
      }
    }
    if (!compact && s.backs('black_pepper')) {
      ate('black_pepper');
      for (final p in scatter(20, r * 0.6)) {
        dot(p, 0.9, const Color(0xCC4A3B30));
      }
    }
    herbs(s, [const Offset(2, -30), if (!compact) const Offset(34, 40)], 10);
  }

  void boiledEggs(CoverSpec s, double r) {
    final filled = s.variant == CoverVariant.filled;
    final places = [const Offset(-26, -26), const Offset(24, -30), const Offset(-32, 22), const Offset(18, 16)];
    var i = 0;
    for (final p in places.take(filled ? 4 : 3)) {
      final a = -0.5 + i * 0.35;
      halfEgg(p, count(22, 26).toDouble(), a);
      if (filled) {
        dollop(p + polar(a, 3), count(11, 14).toDouble(), food: 'egg', c: const Color(0xFFF7D45E));
        if (s.has(Garnish.parsley)) parsleyLeaf(p + const Offset(3, -2), 7, a);
      }
      i++;
    }
    if (!filled && s.backs('bread')) {
      ate('bread');
      // Toast triangles.
      for (final at in const [Offset(30, 24), Offset(2, 46)]) {
        final tri = Path()
          ..moveTo(-28, 16)
          ..lineTo(28, 16)
          ..lineTo(0, -24)
          ..close();
        final path = placed(tri, at, at.dx > 10 ? -0.8 : 0.15);
        solid(path, const Color(0xFFE3AC58), lift: 3);
        line(path, const Color(0xFFAD6A24), 3);
      }
    }
    herbs(s, [const Offset(-6, 0), if (!compact) const Offset(44, -4)], 11);
  }

  // ---- pancakes -------------------------------------------------------------

  /// Soft lacy browning: small spots in loose groups.
  void _crepeSpots(Path shape, Offset center, double r) {
    canvas.save();
    canvas.clipPath(shape);
    for (final p in scatter(count(4, 2), r * 0.7, center: center)) {
      stain(p, rnd.range(9, 15), const Color(0xFFC98A2C), 0.3);
      if (compact) continue;
      for (final q in scatter(7, 13, center: p, jitter: 0.2)) {
        dot(q, rnd.range(0.7, 2), const Color(0x70A86818));
      }
    }
    canvas.restore();
  }

  void thinPancakes(CoverSpec s, double r) {
    if (s.variant == CoverVariant.filled) {
      _filledPancakes(s, r);
      return;
    }
    const c = Color(0xFFF2C463);
    // Four crepes folded in quarters, fanned over each other.
    const turns = [-2.85, -2.1, -1.35, -0.6];
    const tips = [Offset(-8, 30), Offset(-2, 34), Offset(6, 33), Offset(12, 28)];
    final len = r * 1.22;
    for (var i = 0; i < 4; i++) {
      final k = len * rnd.range(0.95, 1.02);
      // A quarter circle with a softly wavy round edge; the tip is the origin.
      final fold = Path()..moveTo(0, 6);
      const steps = 6;
      const spread = 1.16;
      Offset rim(double t, double out) => polar(-spread / 2 + spread * t, k * out);
      fold.lineTo(rim(0, 0.94).dx, rim(0, 0.94).dy);
      for (var j = 0; j < steps; j++) {
        final mid = rim((j + 0.5) / steps, 1.05 + rnd.range(-0.03, 0.04));
        final end = rim((j + 1) / steps, j == steps - 1 ? 0.94 : 0.98);
        fold.quadraticBezierTo(mid.dx, mid.dy, end.dx, end.dy);
      }
      fold.close();
      final at = tips[i];
      final shape = placed(fold, at, turns[i]);
      drop(shape, 5, 0.26);
      solid(shape, i.isEven ? darken(c, 0.07) : lighten(c, 0.1), lift: 0, light: 0.3, shade: 0.12);
      _crepeSpots(shape, at + polar(turns[i], k * 0.6), k * 0.46);
      line(shape, const Color(0xFFA8641A), count(2, 4).toDouble());
      final edge = Path()..addArc(Rect.fromCircle(center: at, radius: k * 0.9), turns[i] - spread / 2.4, spread / 1.2);
      line(edge, const Color(0xCCFFEBB0), count(3, 4).toDouble());
      // The second layer of the fold.
      final flap = Path()
        ..moveTo(at.dx, at.dy)
        ..lineTo((at + polar(turns[i] + 0.12, k * 0.92)).dx, (at + polar(turns[i] + 0.12, k * 0.92)).dy);
      line(flap, const Color(0xCC9A5A14), count(3, 4).toDouble());
      line(flap.shift(const Offset(-1.4, -1.8)), const Color(0x99FFE7A6), 2);
    }
    if (s.pieces.any((p) => p.id == 'banana')) {
      for (var i = 0; i < count(5, 3); i++) {
        final p = polar(0.25 + i * count(34, 60) / 100, r * 0.62) + const Offset(0, 6);
        slice(p, count(11, 16).toDouble(), const Color(0xFFF5E2A2), const Color(0xFFE3C572), 'banana');
      }
    } else if (s.has(Garnish.sourCream)) {
      dollop(const Offset(42, 40), count(17, 23).toDouble(), food: 'sour_cream');
    }
    if (s.has(Garnish.berries)) {
      const spots = [Offset(-42, 42), Offset(-24, 50), Offset(-34, 58), Offset(54, 26)];
      for (var i = 0; i < count(4, 2); i++) {
        berry(spots[i], count(9, 13).toDouble(), i.isEven ? const Color(0xFF8B2350) : const Color(0xFF47356B),
            food: 'frozen_berries');
      }
    }
    if (s.has(Garnish.honey)) drizzle(const Offset(0, -8), r * 1.1, r * 0.4, const Color(0xFFD38E12), 4.5, food: 'honey');
  }

  void _filledPancakes(CoverSpec s, double r) {
    const c = Color(0xFFEFBF60);
    // The filling shows its own product; otherwise just the dish colour.
    final (food, filling) = s.backs('minced_meat')
        ? ('minced_meat', const Color(0xFF8D5134))
        : s.backs('cottage_cheese')
            ? ('cottage_cheese', const Color(0xFFF6EFD9))
            : (null, darken(s.base, 0.2));
    for (var i = 0; i < 4; i++) {
      final at = Offset((i - 1.5) * 4, -42.0 + i * 27);
      final tube = Path()..addRRect(RRect.fromLTRBR(-52, -15, 52, 15, const Radius.circular(14)));
      final shape = placed(tube, at, -0.2);
      solid(shape, c, lift: 5);
      _crepeSpots(shape, at, 48);
      line(shape, const Color(0xAAB9741F), 1.4);
      // The open end shows the filling.
      final end = at + polar(-0.2, 49);
      if (food != null) ate(food);
      solid(blob(end, 8, ry: 12, angle: -0.2), filling, lift: 0, light: 0.25);
    }
    if (s.has(Garnish.sourCream)) dollop(const Offset(40, 46), count(14, 19).toDouble(), food: 'sour_cream');
    herbs(s, [const Offset(-40, 46)], 14);
  }

  void thickPancakes(CoverSpec s, double r) {
    final ids = {for (final p in s.pieces) p.id};
    final battered = s.variant == CoverVariant.battered;
    if (s.variant == CoverVariant.okonomi) return okonomiyaki(s, r);
    if (battered && ids.contains('zucchini')) return batteredZucchini(s, r);
    if (battered && ids.contains('cauliflower')) return batteredCauliflower(s, r);
    var top = const Color(0xFFEDB24C);
    if (ids.contains('potato')) top = const Color(0xFFD99A3C);
    if (ids.contains('zucchini')) top = const Color(0xFFCBAA48);
    final places = compact
        ? const [Offset(-28, -24), Offset(27, -10), Offset(-18, 30)]
        : const [Offset(-34, -32), Offset(22, -39), Offset(-40, 19), Offset(17, 3), Offset(-8, 42)];
    final size = count(32, 36).toDouble();
    for (var i = 0; i < places.length; i++) {
      final at = places[i];
      final rough = ids.contains('potato') ? 0.14 : 0.05;
      final puck = blob(at, size, ry: size * 0.92, wobble: rough, n: 13, angle: rnd.angle());
      // Side of the puck first, then the fried top.
      drop(puck.shift(const Offset(0, 5)), 4, 0.28);
      fill(puck.shift(const Offset(2, 6)), darken(top, 0.22));
      solid(puck, top, lift: 0, edge: false, light: 0.2, shade: 0.1);
      line(puck, darken(top, 0.22), 2);
      stain(at + const Offset(2, 2), size * 0.82, const Color(0xFFA85E14), 0.65);
      stain(at - Offset(size * 0.3, size * 0.32), size * 0.55, const Color(0xFFFFDC8A), 0.6);
      if (!compact) {
        for (final p in scatter(7, size * 0.7, center: at)) {
          oval(p, rnd.range(2, 4), rnd.range(1.4, 2.6), const Color(0x99965012), rnd.angle());
        }
        if (ids.contains('raisins') || ids.contains('frozen_berries')) {
          for (final p in scatter(4, size * 0.6, center: at)) {
            berry(p, 4.4, const Color(0xFF4E2418), food: ids.contains('raisins') ? 'raisins' : 'frozen_berries');
          }
        }
        if (ids.contains('zucchini')) {
          ate('zucchini');
          for (final p in scatter(8, size * 0.66, center: at)) {
            strip(p, 6, 1.6, const Color(0xFF6F8F3A), rnd.angle());
          }
        }
      }
    }
    if (ids.contains('apple')) {
      wedge(const Offset(44, 34), count(17, 22).toDouble(), const Color(0xFFF6E3B0), const Color(0xFFC0412F), -0.9, food: 'apple');
      wedge(const Offset(52, 10), count(15, 20).toDouble(), const Color(0xFFF6E3B0), const Color(0xFFC0412F), -1.4, food: 'apple');
    }
    if (ids.contains('banana')) {
      slice(const Offset(46, 30), count(13, 17).toDouble(), const Color(0xFFF5E2A2), const Color(0xFFE3C572), 'banana');
      slice(const Offset(38, 48), count(13, 17).toDouble(), const Color(0xFFF5E2A2), const Color(0xFFE3C572), 'banana');
    }
    if (s.has(Garnish.sourCream)) dollop(const Offset(39, 33), count(24, 28).toDouble(), food: 'sour_cream');
    if (s.has(Garnish.berries)) {
      berry(const Offset(30, 22), count(7, 10).toDouble(), const Color(0xFF8B2350), food: 'frozen_berries');
      berry(const Offset(43, 30), count(6, 9).toDouble(), const Color(0xFF47356B), food: 'frozen_berries');
    }
    if (s.has(Garnish.honey)) drizzle(const Offset(-8, 0), r * 1.1, r * 0.4, const Color(0xFFD38E12), 4.5, food: 'honey');
    if (!ids.contains('cottage_cheese')) herbs(s, [const Offset(34, 26)], 13);
  }

  // ---- meat -----------------------------------------------------------------

  void patty(Offset at, double rx, double ry, double angle, {Color color = const Color(0xFF8A4B27)}) {
    final path = blob(at, rx, ry: ry, wobble: 0.07, n: 12, angle: angle);
    drop(path.shift(const Offset(0, 3)), 4, 0.3);
    fill(path.shift(const Offset(1.5, 4)), darken(color, 0.4));
    solid(path, color, lift: 0, light: 0.2, shade: 0.24);
    canvas.save();
    canvas.clipPath(path);
    stain(at - Offset(rx * 0.25, ry * 0.35), rx * 0.8, const Color(0xFFCE8638), 0.75);
    for (final p in scatter(count(16, 3), rx, center: at)) {
      stain(p, rnd.range(3, 8), rnd.next() > 0.5 ? const Color(0xFF4F2410) : const Color(0xFFC98440), 0.75);
    }
    canvas.restore();
    gloss(at + Offset(-rx * 0.35, -ry * 0.42), rx * 0.22, ry * 0.11, 0.35);
  }

  void cutlets(CoverSpec s, double r) {
    final ids = {for (final p in s.pieces) p.id};
    final meat = ids.contains('minced_meat') || ids.contains('pork') || ids.contains('beef');
    switch (s.variant) {
      case CoverVariant.meatballs when ids.contains('cheese') && !ids.contains('minced_meat'):
        cheeseBalls(s, r);
      case CoverVariant.meatballs:
        final sauced = ids.contains('tomato') || ids.contains('sour_cream') || ids.contains('rice') || ids.contains('cabbage');
        final sauce = ids.contains('minced_meat') && sauced ? const Color(0xFFBE4A24) : s.base;
        if (sauced) {
          solid(blob(Offset.zero, r * 0.9, wobble: 0.06, n: 14), sauce, lift: 2, edge: false);
        }
        const color = Color(0xFF93512C);
        for (final p in scatter(count(8, 5), r * 0.62, jitter: 0.02)) {
          final size = count(19, 24).toDouble();
          patty(p, size, size * 0.94, rnd.angle(), color: color);
          if (sauced) stain(p + Offset(size * 0.2, size * 0.3), size * 0.75, sauce, 0.6);
        }
        herbs(s, [const Offset(-6, -4), const Offset(26, 22), if (!compact) const Offset(-30, 28)], 11);
        if (s.backs('sour_cream')) dollop(const Offset(34, -30), count(13, 18).toDouble(), food: 'sour_cream');
      case CoverVariant.nuggets:
        final dip = s.backs('red_sauce');
        canvas.save();
        if (!dip) _centred(const Offset(10, -6));
        for (final p in scatter(count(9, 5), r * 0.54, center: const Offset(-10, 6), jitter: 0.02)) {
          final size = count(18, 24).toDouble();
          final path = blob(p, size, ry: size * 0.76, wobble: 0.18, n: 9, angle: rnd.angle());
          solid(path, const Color(0xFFD9942F), lift: 4, light: 0.3, shade: 0.24);
          if (!compact) {
            for (final d in scatter(10, size * 0.7, center: p)) {
              dot(d, rnd.range(0.9, 2), rnd.next() > 0.5 ? const Color(0xAAFFD98A) : const Color(0xAA9A5A14));
            }
          }
        }
        if (dip) {
          ate('red_sauce');
          sauceBowl(const Offset(32, -32), count(23, 28).toDouble(), const Color(0xFFBE2E22));
        }
        canvas.restore();
      default:
        // Side at the lower right, three patties at the upper left; without
        // a side the patties take the middle.
        final side = s.backs('cucumber') || s.backs('tomato');
        canvas.save();
        if (side) {
          herbs(s, [const Offset(46, -26)], 13);
          freshSide(s, const Offset(36, 30), count(13, 17).toDouble());
        } else {
          _centred(const Offset(22, 8));
        }
        if (ids.contains('hake')) {
          // Fish cutlets: small oval pucks.
          final places = compact
              ? const [Offset(-32, -28), Offset(-38, 12), Offset(2, -32), Offset(-4, -2)]
              : const [Offset(-30, -38), Offset(8, -36), Offset(-44, -6), Offset(-6, -4), Offset(-34, 28)];
          for (var i = 0; i < places.length; i++) {
            patty(places[i], count(20, 21).toDouble(), count(15, 16).toDouble(), -0.4 + (i % 3) * 0.3,
                color: const Color(0xFFDDA347));
          }
        } else {
          final color = meat ? const Color(0xFF82431F) : const Color(0xFFC07A2E);
          patty(const Offset(-28, -30), 34, 23, -0.5, color: color);
          patty(const Offset(-36, 14), 34, 23, 0.15, color: color);
          patty(const Offset(-8, -2), 35, 24, -0.25, color: color);
        }
        herbs(s, [const Offset(-6, -4), if (!compact) const Offset(-32, -32)], 11);
        canvas.restore();
    }
  }

  /// Moves and slightly enlarges a main item that has no side beside it.
  void _centred(Offset by) {
    canvas.translate(by.dx, by.dy);
    canvas.scale(1.12);
  }

  bool _hasSide(CoverSpec s) => const ['rice', 'buckwheat', 'potato', 'cucumber', 'tomato'].any(s.backs);

  void _side(CoverSpec s, Offset at) {
    if (s.backs('rice')) {
      ate('rice');
      grainHeap(at, count(36, 38).toDouble(), const Color(0xFFF3EAD2));
    } else if (s.backs('buckwheat')) {
      ate('buckwheat');
      grainHeap(at, count(36, 38).toDouble(), const Color(0xFF9C6432));
    } else if (s.backs('potato')) {
      if (s.variant == CoverVariant.sausages && s.backs('milk')) {
        mash(at, 38, butter: s.backs('butter'));
      } else {
        for (final p in scatter(count(7, 4), 30, center: at)) {
          wedge(p, count(18, 23).toDouble(), const Color(0xFFF2CF72), const Color(0xFFC8872E), rnd.angle(), food: 'potato');
        }
      }
    } else {
      freshSide(s, at, count(13, 17).toDouble());
    }
  }

  void _sausage(Offset at, double len, double angle) {
    final path = Path()
      ..moveTo(-len, 0)
      ..quadraticBezierTo(0, -len * 0.3, len, 0);
    ate('sausages');
    final p = placed(path, at, angle);
    line(p.shift(const Offset(3, 5)), const Color(0x443B1D0C), 17);
    line(p, const Color(0xFF9C3D28), 17);
    line(p.shift(const Offset(-1, -1.5)), const Color(0xFFC4603F), 12);
    line(p.shift(const Offset(-2.5, -3.5)), const Color(0x99F4A684), 3.6);
    for (final k in const [-0.45, 0.0, 0.45]) {
      line(placed(Path()..moveTo(len * k - 4, -len * 0.15 - 5)..lineTo(len * k + 4, -len * 0.15 + 6), at, angle),
          const Color(0xAA6E2414), 2.4);
    }
  }

  void meatWithSide(CoverSpec s, double r) {
    final ids = {for (final p in s.pieces) p.id};
    const sideAt = Offset(30, 24);
    // Without a side the main item takes the middle.
    canvas.save();
    if (!_hasSide(s) && s.variant != CoverVariant.herring) {
      _centred(switch (s.variant) {
        CoverVariant.chops || CoverVariant.schnitzel => const Offset(12, 12),
        CoverVariant.sausages => const Offset(14, 0),
        CoverVariant.drumsticks => const Offset(18, 8),
        _ => const Offset(12, 4),
      });
    }
    switch (s.variant) {
      case CoverVariant.sausages:
        _side(s, sideAt);
        _sausage(const Offset(-30, -20), 36, -0.75);
        _sausage(const Offset(-14, 0), 36, -0.75);
        if (!compact) _sausage(const Offset(2, 22), 32, -0.75);
      case CoverVariant.drumsticks:
        _side(s, sideAt);
        final honey = ids.contains('soy_sauce') || s.has(Garnish.honey);
        for (var i = 0; i < count(3, 2); i++) {
          final at = [const Offset(-30, -26), const Offset(-32, 18), const Offset(6, -38)][i];
          drumstick(at, [-0.55, 0.25, -1.15][i], honey ? const Color(0xFF9A4A16) : const Color(0xFFC57A2A));
        }
      case CoverVariant.chops:
        _side(s, const Offset(34, 36));
        _chop(const Offset(-12, -12));
      case CoverVariant.schnitzel:
        _side(s, const Offset(34, 36));
        _schnitzel(const Offset(-12, -12));
      case CoverVariant.fish:
        _side(s, const Offset(32, 34));
        _fillet(const Offset(-6, -30), -0.5);
        _fillet(const Offset(-20, 10), -0.5);
        if (s.backs('lemon')) {
          slice(const Offset(-4, -32), count(12, 16).toDouble(), const Color(0xFFF9E989), const Color(0xFFE5B81E), 'lemon');
        }
      case CoverVariant.herring:
        if (s.backs('potato')) ate('potato');
        for (final p in scatter(s.backs('potato') ? count(5, 3) : 0, 30, center: const Offset(-22, 8))) {
          final size = count(21, 27).toDouble();
          solid(blob(p, size, ry: size * 0.86, wobble: 0.08), const Color(0xFFF2D98C), lift: 4);
          gloss(p - Offset(size * 0.3, size * 0.3), size * 0.3, size * 0.18, 0.4);
        }
        if (s.backs('herring')) ate('herring');
        for (var i = 0; i < count(4, 3); i++) {
          final at = Offset(14.0 + i * 13, -34.0 + i * 17);
          final body = Path()..addRRect(RRect.fromLTRBR(-30, -9, 30, 9, const Radius.circular(8)));
          solid(placed(body, at, -0.75), const Color(0xFFB9A79C), lift: 3, light: 0.3);
          line(placed(Path()..moveTo(-26, -6)..lineTo(26, -6), at, -0.75), const Color(0xFF66747C), 5);
        }
        if (s.backs('onion')) {
          ring(const Offset(30, -8), 11, const Color(0xFFF1E3C4), const Color(0xFF9A5A8A), 1, food: 'onion');
          ring(const Offset(-2, 34), 10, const Color(0xFFF1E3C4), const Color(0xFF9A5A8A), 3, food: 'onion');
        }
      default:
        _side(s, sideAt);
        const places = [Offset(-26, -30), Offset(-40, 4), Offset(-8, -8), Offset(-24, 30), Offset(8, -36)];
        for (var i = 0; i < count(5, 3); i++) {
          chunk(places[i], count(20, 24).toDouble(), const Color(0xFFB56B2C), rnd.angle());
        }
        if (s.base.computeLuminance() < 0.35) {
          drizzle(const Offset(-20, -4), 64, 30, s.base, 6, food: null);
        }
    }
    herbs(s, [const Offset(-4, -2), if (!compact) const Offset(-36, -36), if (!compact) const Offset(36, 22)], 11);
    canvas.restore();
  }

  void drumstick(Offset at, double angle, Color c) {
    final bone = Path()..addRRect(RRect.fromLTRBR(14, -5.5, 46, 5.5, const Radius.circular(4)));
    solid(placed(bone, at, angle), const Color(0xFFEFE3C8), lift: 3);
    solid(placed(Path()..addOval(const Rect.fromLTRB(40, -10, 52, 1))..addOval(const Rect.fromLTRB(40, -2, 52, 10)), at, angle),
        const Color(0xFFEFE3C8), lift: 2, edge: false);
    final meat = Path()
      ..moveTo(24, -7)
      ..cubicTo(8, -10, -6, -26, -22, -23)
      ..cubicTo(-42, -19, -42, 19, -22, 23)
      ..cubicTo(-6, 26, 8, 10, 24, 7)
      ..close();
    final shape = placed(meat, at, angle);
    solid(shape, c, lift: 5, light: 0.28, shade: 0.3);
    canvas.save();
    canvas.clipPath(shape);
    for (final p in scatter(count(9, 3), 24, center: at + polar(angle + math.pi, 12))) {
      stain(p, rnd.range(4, 9), const Color(0xFF5C2408), 0.55);
    }
    canvas.restore();
    gloss(at + polar(angle + math.pi, 18) + const Offset(-4, -9), 10, 4.5, 0.45);
  }

  static const _chopOutline = [
    Offset(-58, -8), Offset(-46, -34), Offset(-20, -38), Offset(4, -46), Offset(34, -38),
    Offset(50, -16), Offset(58, 6), Offset(44, 32), Offset(14, 38), Offset(-14, 44), Offset(-44, 30),
  ];

  /// A pounded piece in breadcrumbs: a golden, ragged crust.
  void _schnitzel(Offset at) {
    final edge = <Offset>[];
    for (var i = 0; i < _chopOutline.length; i++) {
      final a = _chopOutline[i], b = _chopOutline[(i + 1) % _chopOutline.length];
      edge
        ..add(a * rnd.range(0.95, 1.07))
        ..add(Offset.lerp(a, b, 0.5)! * rnd.range(0.92, 1.1));
    }
    final shape = placed(smoothClosed(edge), at, -0.35);
    drop(shape, 6, 0.3);
    fill(shape.shift(const Offset(0, 5)), const Color(0xFF9A5A16));
    solid(shape, const Color(0xFFE09A2E), lift: 0, light: 0.3, shade: 0.2);
    canvas.save();
    canvas.clipPath(shape);
    for (final p in scatter(count(9, 4), 48, center: at)) {
      stain(p, rnd.range(9, 17), rnd.next() > 0.5 ? const Color(0xFFB36410) : const Color(0xFFFFCB62), 0.8);
    }
    for (final p in scatter(count(95, 18), 56, center: at)) {
      final size = count(3, 6).toDouble() * rnd.range(0.7, 1.25);
      final a = rnd.angle();
      oval(p + const Offset(1, 1.5), size, size * 0.66, const Color(0x777A430A), a);
      oval(p, size, size * 0.66, rnd.next() > 0.3 ? const Color(0xFFFFD27A) : const Color(0xFFA8610F), a);
    }
    canvas.restore();
  }

  /// A fried chop without crumbs: smooth, darker, marked by the grill.
  void _chop(Offset at) {
    final shape = placed(smoothClosed(_chopOutline), at, -0.35);
    drop(shape, 6, 0.3);
    fill(shape.shift(const Offset(0, 5)), const Color(0xFF5A2A0C));
    solid(shape, const Color(0xFFA45A24), lift: 0, light: 0.24, shade: 0.24);
    canvas.save();
    canvas.clipPath(shape);
    for (final x in const [-24.0, 2.0, 28.0]) {
      final mark = Path()
        ..moveTo(x + 14, -38)
        ..lineTo(x - 14, 34);
      line(placed(mark, at, -0.35), const Color(0xE6401A06), compact ? 6 : 3.4);
    }
    canvas.restore();
    gloss(at + const Offset(-24, -18), 14, 6, 0.3);
  }

  /// A long fish fillet: broad at the head, narrowing to the tail fin.
  void _fillet(Offset at, double angle) {
    final body = Path()
      ..moveTo(-52, -4)
      ..cubicTo(-52, -24, -24, -24, 2, -16)
      ..cubicTo(20, -10, 30, -6, 42, -5)
      ..lineTo(60, -16)
      ..quadraticBezierTo(52, 0, 60, 16)
      ..lineTo(42, 6)
      ..cubicTo(26, 9, 8, 20, -22, 21)
      ..cubicTo(-44, 22, -52, 12, -52, -4)
      ..close();
    final shape = placed(body, at, angle);
    solid(shape, const Color(0xFFE6AC48), lift: 5, light: 0.35, shade: 0.25);
    line(shape, const Color(0xFFA8681C), 1.6);
    line(placed(Path()..moveTo(-44, 0)..quadraticBezierTo(-6, -4, 40, 0), at, angle), const Color(0xAA9A5A16), 2.4);
    for (var i = 0; i < 4; i++) {
      final x = -32.0 + i * 17;
      final k = 1 - i * 0.18;
      line(placed(Path()..moveTo(x + 8, -13 * k)..quadraticBezierTo(x, -5, x - 2, -2), at, angle), const Color(0x99FFE7AC), 2.6);
      line(placed(Path()..moveTo(x + 8, 13 * k)..quadraticBezierTo(x, 6, x - 2, 3), at, angle), const Color(0x99FFE7AC), 2.6);
    }
  }

  void _strand(Path path, Color c, double w) {
    line(path.shift(Offset(w * 0.35, w * 0.55)), const Color(0x443B1D0C), w);
    line(path, darken(c, 0.14), w);
    line(path.shift(Offset(-w * 0.12, -w * 0.18)), lighten(c, 0.12), w * 0.62);
  }

  /// A nest of curled spaghetti.
  void _nest(Offset at, double r, Color c) {
    stain(at + const Offset(4, 6), r * 1.3, const Color(0xFF3B1D0C), 0.25);
    solid(blob(at, r * 0.92, wobble: 0.1), darken(c, 0.22), lift: 0, edge: false);
    for (var i = 0; i < count(17, 6); i++) {
      final rr = r * rnd.range(0.35, 1.0);
      final centre = at + Offset(rnd.range(-0.16, 0.16) * r, rnd.range(-0.16, 0.16) * r);
      final path = Path()
        ..addArc(
          Rect.fromCenter(center: Offset.zero, width: rr * 2, height: rr * 2 * rnd.range(0.66, 1)),
          rnd.angle(),
          rnd.range(2.2, 4.6),
        );
      _strand(placed(path, centre, rnd.angle()), i % 4 == 0 ? lighten(c, 0.18) : c, count(5, 9).toDouble());
    }
  }

  void _elbow(Offset at, double s, double angle) {
    final path = placed(Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: s), math.pi * 0.1, math.pi * 1.05), at, angle);
    line(path.shift(const Offset(2, 3.4)), const Color(0x443B1D0C), s * 0.82);
    line(path, const Color(0xFFD99F38), s * 0.82);
    line(path.shift(const Offset(-0.8, -1.2)), const Color(0xFFF6CF6C), s * 0.5);
    line(path.shift(const Offset(-1.6, -2.4)), const Color(0x99FFF0BC), s * 0.14);
  }

  void pasta(CoverSpec s, double r) {
    const c = Color(0xFFF2C75C);
    final ids = {for (final p in s.pieces) p.id};
    final extras = [
      for (final p in s.pieces)
        if (p.shape != PieceShape.noodle && p.id != 'minced_meat' && p.id != 'cheese') p,
    ];
    final meat = ids.contains('minced_meat');
    final red = ids.contains('tomato') || meat;
    if (s.variant == CoverVariant.elbows) {
      var i = 0;
      for (final p in scatter(count(44, 14), r * 0.76, jitter: 0.04)) {
        _elbow(p, count(9, 14).toDouble(), rnd.angle() + i++);
      }
      if (ids.contains('cheese') && !ids.contains('sausages')) {
        ate('cheese');
        for (final p in scatter(count(6, 3), r * 0.55)) {
          stain(p, rnd.range(18, 28), const Color(0xFFF2A91E), 0.85);
        }
      }
    } else {
      _nest(const Offset(-26, -20), r * 0.46, c);
      _nest(const Offset(28, -10), r * 0.45, c);
      _nest(const Offset(-2, 28), r * 0.47, c);
    }
    if (meat) {
      // Sauce in the middle with crumbs of meat.
      final sauce = s.variant == CoverVariant.elbows ? const Color(0xFF9A5A30) : const Color(0xFFB43A1C);
      if (s.variant != CoverVariant.elbows) {
        solid(blob(const Offset(0, -2), r * 0.43, wobble: 0.2, n: 12), sauce, lift: 2.5, edge: false, light: 0.18);
      }
      for (final p in scatter(count(34, 10), r * (s.variant == CoverVariant.elbows ? 0.7 : 0.4), center: const Offset(0, -2))) {
        final size = count(5, 8).toDouble() * rnd.range(0.7, 1.3);
        solid(blob(p, size, wobble: 0.25, n: 7), rnd.next() > 0.3 ? const Color(0xFF80391F) : sauce,
            lift: 1.4, edge: false, light: 0.24);
      }
      if (!compact && s.backs('carrot')) {
        ate('carrot');
        for (final p in scatter(9, r * 0.36)) {
          cube(p, 3.4, const Color(0xFFE8822E), rnd.angle());
        }
      }
    } else if (red) {
      solid(blob(const Offset(0, -2), r * 0.34, wobble: 0.22, n: 11), const Color(0xFFC53B20), lift: 2.5, edge: false);
    } else if (ids.contains('pumpkin') || ids.contains('cream')) {
      for (final p in scatter(count(6, 3), r * 0.5)) {
        stain(p, 22, const Color(0xFFF7E8C0), 0.85);
      }
    }
    final chunks = [
      for (final p in extras)
        // In a meat sauce the vegetables are cooked into it.
        if (!meat || !const {'tomato', 'carrot', 'onion'}.contains(p.id)) p,
    ];
    if (chunks.isNotEmpty) {
      var i = 0;
      for (final p in scatter(count(9, 4), r * 0.56)) {
        piece(chunks[i++ % chunks.length], p, count(12, 17).toDouble());
      }
    }
    if (ids.contains('cheese') && meat && !compact) {
      ate('cheese');
      for (final p in scatter(22, r * 0.34)) {
        strip(p, 6, 1.5, const Color(0xFFFBE9B0), rnd.angle());
      }
    }
    if (!compact && s.backs('black_pepper')) {
      ate('black_pepper');
      for (final p in scatter(20, r * 0.7)) {
        dot(p, 1.1, const Color(0xFF4A3B30));
      }
    }
    herbs(s, [const Offset(-2, -6), if (!compact) const Offset(-40, 14)], 13);
  }

  void noodles(CoverSpec s, double r) {
    final soy = s.pieces.any((p) => p.id == 'soy_sauce') || s.base.computeLuminance() < 0.3;
    final c = soy ? const Color(0xFFE3AC48) : const Color(0xFFF1C75E);
    stain(Offset.zero, r, const Color(0xFF8A4E18), 0.6);
    for (var i = 0; i < count(46, 14); i++) {
      final a = scatter(1, r * 0.55).first;
      final len = r * rnd.range(0.3, 0.55);
      final path = Path()
        ..moveTo(-len, 0)
        ..cubicTo(-len * 0.4, -len * 0.8, len * 0.3, len * 0.8, len, -len * 0.1);
      _strand(placed(path, a, rnd.angle()), i % 5 == 0 ? lighten(c, 0.2) : c, count(4, 8).toDouble());
    }
    final veg = [
      for (final p in s.pieces)
        if (p.shape != PieceShape.noodle && p.id != 'egg') p,
    ];
    if (veg.isNotEmpty) {
      var i = 0;
      for (final p in scatter(count(10, 4), r * 0.66)) {
        piece(veg[i++ % veg.length], p, count(12, 17).toDouble());
      }
    }
    if (s.pieces.any((p) => p.id == 'egg')) {
      halfEgg(const Offset(24, -24), count(22, 27).toDouble(), -0.6);
    }
    if (s.has(Garnish.springOnion)) {
      for (final p in scatter(count(8, 3), r * 0.55)) {
        springRing(p, count(6, 9).toDouble(), const Color(0xFF5F8F32), rnd.angle());
      }
    }
  }

  void grains(CoverSpec s, double r) {
    final ids = {for (final p in s.pieces) p.id};
    final pilaf = ids.contains('rice') && ids.contains('carrot') && (ids.contains('pork') || ids.contains('chicken_fillet'));
    var c = const Color(0xFFF3EAD2);
    if (pilaf) c = const Color(0xFFEDB347);
    if (ids.contains('buckwheat')) c = const Color(0xFF9C6432);
    if (ids.contains('millet')) c = const Color(0xFFE9BC45);
    if (ids.contains('pearl_barley')) c = const Color(0xFFD5BC92);
    if (ids.contains('soy_sauce')) c = const Color(0xFFDDB264);
    if (ids.contains('curry_powder')) c = const Color(0xFFE5AE1C);
    grainHeap(Offset.zero, r * 0.92, c, density: 120);
    final dal = s.variant == CoverVariant.dal;
    final lentils = s.backs('lentils');
    if (dal) {
      redLentilSauce(r);
    } else if (lentils) {
      lentilGrains(Offset.zero, r * 0.76, count(80, 20), darkLentils);
      if (s.backs('onion')) {
        friedOnion(Offset.zero, r * 0.56);
        friedOnionRings(Offset.zero, r * 0.52);
      }
    }
    final top = [
      for (final p in s.pieces)
        // The onion of a lentil dish is already there, fried.
        if (p.shape != PieceShape.grain && p.shape != PieceShape.egg && !(lentils && p.id == 'onion')) p,
    ];
    final meats = top.where((p) => p.shape == PieceShape.chunk).toList();
    final veg = top.where((p) => p.shape != PieceShape.chunk).toList();
    if (veg.isNotEmpty) {
      var i = 0;
      for (final p in scatter(count(17, 6), r * 0.7)) {
        final v = veg[i++ % veg.length];
        if (v.id == 'carrot') {
          ate(v.id);
          strip(p, count(14, 19).toDouble(), count(4, 6).toDouble(), v.color, rnd.angle());
        } else {
          piece(v, p, count(9, 14).toDouble());
        }
      }
    }
    if (meats.isNotEmpty) {
      var i = 0;
      for (final p in scatter(count(7, 4), r * 0.54)) {
        final m = meats[i++ % meats.length];
        ate(m.id);
        cube(p, count(12, 17).toDouble(), darken(m.color, 0.18), rnd.angle());
      }
    }
    if (ids.contains('egg')) {
      halfEgg(const Offset(-22, -18), count(20, 25).toDouble(), -0.5);
      halfEgg(const Offset(20, 14), count(20, 25).toDouble(), 0.6);
    }
    if (pilaf && s.has(Garnish.garlic)) {
      ate('garlic');
      // The whole head of garlic on top, as pilaf is served.
      final size = count(14, 18).toDouble();
      solid(blob(Offset.zero, size, wobble: 0.1, n: 9), const Color(0xFFEFE2C8), lift: 4, light: 0.45);
      for (var i = 0; i < 6; i++) {
        line(Path()..moveTo(0, 0)..lineTo(polar(i * 1.05, size * 0.85).dx, polar(i * 1.05, size * 0.85).dy),
            const Color(0x77997A6A), 1.2);
      }
      dot(Offset.zero, size * 0.16, const Color(0xFFB39A78));
    }
    herbs(s, [const Offset(30, -34), if (!compact) const Offset(-42, 26)], 12);
  }

  // ---- potatoes and vegetables ----------------------------------------------

  void potatoes(CoverSpec s, Size area) {
    final r = math.min(area.width, area.height);
    final places = <Offset>[];
    void grid(int cols, int rows) {
      for (var y = 0; y < rows; y++) {
        for (var x = 0; x < cols; x++) {
          places.add(Offset(
            -area.width + (x + 0.5) * 2 * area.width / cols + rnd.range(-5, 5),
            -area.height + (y + 0.5) * 2 * area.height / rows + rnd.range(-5, 5),
          ));
        }
      }
    }

    if (s.variant != CoverVariant.mash && s.backs('potato')) ate('potato');
    switch (s.variant) {
      case CoverVariant.mash:
        mash(Offset.zero, r * 0.86, butter: s.backs('butter'));
      case CoverVariant.fried:
        for (final p in scatter(count(30, 10), r * 0.8, jitter: 0.05)) {
          wedge(p, count(16, 24).toDouble(), const Color(0xFFF0C152), const Color(0xFFB8741C), rnd.angle(), food: 'potato');
        }
        for (final p in scatter(s.backs('onion') ? count(9, 4) : 0, r * 0.7)) {
          ring(p, count(10, 14).toDouble(), const Color(0xFFF4E2B4), const Color(0xFFC08A40), rnd.angle(), food: 'onion');
        }
      case CoverVariant.boiled:
        for (final p in scatter(count(6, 4), r * 0.6, jitter: 0.02)) {
          final size = count(24, 30).toDouble();
          solid(blob(p, size, ry: size * 0.8, wobble: 0.07, angle: rnd.angle()), const Color(0xFFF3D786), lift: 5, light: 0.35);
          gloss(p - Offset(size * 0.3, size * 0.3), size * 0.28, size * 0.16, 0.45);
        }
        if (s.backs('butter')) {
          ate('butter');
          stain(Offset.zero, r * 0.5, const Color(0xFFF2B928), 0.55);
        }
      case CoverVariant.chips:
        for (final p in scatter(count(19, 8), r * 0.95, jitter: 0.06)) {
          final size = count(25, 32).toDouble();
          final path = blob(p, size, ry: size * 0.74, wobble: 0.1, angle: rnd.angle());
          solid(path, const Color(0xFFF0C04C), lift: 3.5, edge: false, light: 0.35);
          line(path, const Color(0xFFB9721C), count(3, 4).toDouble());
          stain(p, size * 0.6, const Color(0xFFFFE596), 0.75);
        }
      case CoverVariant.accordion:
        grid(compact ? 2 : 3, 2);
        for (final p in places) {
          final rx = area.width / (compact ? 2 : 3) * 0.86, ry = area.height / 2 * 0.7;
          final path = blob(p, rx, ry: ry, wobble: 0.04, angle: -0.3);
          solid(path, const Color(0xFFE9AE44), lift: 5, light: 0.3, shade: 0.22);
          canvas.save();
          canvas.clipPath(path);
          for (var i = -3; i <= 3; i++) {
            final x = i * rx / 3.4;
            final cut = Path()
              ..moveTo(x + 5, -ry)
              ..quadraticBezierTo(x - 3, 0, x + 5, ry);
            line(placed(cut, p, -0.3), const Color(0xCC9A5A16), count(3, 4).toDouble());
            line(placed(cut, p + const Offset(3, 1), -0.3), const Color(0xCCFFE59C), 2.4);
          }
          canvas.restore();
        }
      case CoverVariant.smashed:
        grid(compact ? 2 : 3, 2);
        for (final p in places) {
          final size = r * (compact ? 0.44 : 0.4);
          final path = blob(p, size, wobble: 0.2, n: 12);
          solid(path, const Color(0xFFDD9C36), lift: 5, light: 0.3, shade: 0.2);
          solid(blob(p, size * 0.62, wobble: 0.24), const Color(0xFFF4CF70), lift: 0, edge: false);
          for (final d in scatter(count(4, 1), size * 0.5, center: p)) {
            stain(d, size * 0.3, const Color(0xFFFFF0B8), 0.95);
          }
        }
      default:
        final size = count(23, 29).toDouble();
        for (final p in scatter(count(17, 7), r, jitter: 0.03)) {
          final spread = inside(p, r, area.width - size, area.height - size);
          wedge(spread, size, const Color(0xFFF0BE4E), const Color(0xFFAD6418), rnd.angle(), food: 'potato');
        }
    }
    final ids = {for (final p in s.pieces) p.id};
    if (ids.contains('cheese') && s.variant == CoverVariant.accordion) {
      ate('cheese');
      for (final p in scatter(count(20, 5), r * 0.8)) {
        stain(p, 8, const Color(0xFFFFE68A), 0.9);
      }
    }
    if (!compact && s.variant != CoverVariant.mash && s.backs('spice_flecks')) {
      ate('spice_flecks');
      for (final p in scatter(22, r * 0.85)) {
        dot(p, 1.3, const Color(0xCCA5371C));
      }
    }
    herbs(s, [const Offset(-16, -12), const Offset(24, 18), if (!compact) const Offset(40, -30), if (!compact) const Offset(-40, 28)], 12);
  }

  void vegetables(CoverSpec s, Size area) {
    final r = math.min(area.width, area.height);
    final cucumbers = s.pieces.length <= 1 && s.pieces.any((p) => p.id == 'cucumber');
    final cauliflower = s.pieces.length <= 1 && s.pieces.any((p) => p.id == 'cauliflower');
    // Nothing sticks out over the walls.
    canvas.save();
    canvas.clipRRect(RRect.fromLTRBR(-area.width - 3, -area.height - 3, area.width + 3, area.height + 3,
        Radius.circular(s.vessel == CoverVessel.bakingDish ? 22 : area.width)));
    if (cucumbers) {
      _pickles(s);
    } else if (cauliflower) {
      cauliflowerMound(r, golden: s.variant == CoverVariant.fried);
    } else {
      final list = s.pieces;
      if (list.isNotEmpty) {
        // A dish from the oven is filled to the corners.
        final wide = area.width > area.height;
        var i = 0;
        final baked = s.vessel == CoverVessel.bakingDish;
        for (final p in scatter(wide ? count(38, 12) : count(24, 9), r, jitter: 0.02)) {
          final v = list[i++ % list.length];
          final size = count(wide ? 15 : 14, 19).toDouble() * rnd.range(0.88, 1.12);
          // Long shreds and rings reach further than their size.
          final rim = !baked ? 10.0 : size * (v.shape == PieceShape.strip ? 1.7 : 1.2);
          piece(v, inside(p, r, area.width - rim, area.height - rim), size);
        }
      }
    }
    if (s.variant == CoverVariant.fried && !cauliflower) {
      for (final p in scatter(count(20, 7), r * 0.9)) {
        stain(Offset(p.dx * area.width / r, p.dy * area.height / r), rnd.range(9, 17), const Color(0xFFC9781A), 0.6);
      }
    }
    if (!cucumbers) herbs(s, [const Offset(-18, -14), const Offset(26, 20), if (!compact) const Offset(8, -34)], 13);
    canvas.restore();
  }

  /// A whole bumpy cucumber with blunt ends, [len] is half its length.
  void _cucumber(Offset at, double len, double angle) {
    ate('cucumber');
    const c = Color(0xFF5F8A2C);
    final body = Path()..addRRect(RRect.fromLTRBR(-17, -len, 17, len, const Radius.circular(17)));
    solid(placed(body, at, angle), c, lift: 6, light: 0.35, shade: 0.35);
    for (final x in const [-7.0, 5.0]) {
      line(placed(Path()..moveTo(x, -len + 16)..lineTo(x, len - 16), at, angle), const Color(0x55D8EC8C), compact ? 5 : 3);
    }
    final along = polar(angle + math.pi / 2, 1), across = polar(angle, 1);
    for (var i = 0; i < count(11, 4); i++) {
      final y = -len + 14 + i * (2 * len - 28) / (count(11, 4) - 1);
      final p = at + along * y + across * (i.isEven ? -10.0 : 10.0) * rnd.range(0.4, 1.2);
      dot(p + const Offset(0.8, 1.2), count(3, 4).toDouble(), const Color(0x88243C0C));
      dot(p, count(2, 3).toDouble(), const Color(0xFFB4D060));
    }
    dot(at - along * (len - 4), 4, const Color(0xFFB9A86A));
  }

  /// A cucumber cut lengthwise: pale flesh and two rows of seeds.
  void _cucumberHalf(Offset at, double len, double angle) {
    ate('cucumber');
    final skin = Path()..addRRect(RRect.fromLTRBR(-18, -len, 18, len, const Radius.circular(18)));
    solid(placed(skin, at, angle), const Color(0xFF557F26), lift: 6, light: 0.3, shade: 0.25);
    final flesh = Path()..addRRect(RRect.fromLTRBR(-13.5, -len + 5, 13.5, len - 5, const Radius.circular(13)));
    solid(placed(flesh, at, angle), const Color(0xFFDDEBA8), lift: 0, edge: false, light: 0.3, shade: 0.08);
    line(placed(Path()..moveTo(0, -len + 14)..lineTo(0, len - 14), at, angle), const Color(0x88A9C468), 7);
    final along = polar(angle + math.pi / 2, 1), across = polar(angle, 1);
    for (var i = 0; i < count(8, 4); i++) {
      final y = -len + 15 + i * (2 * len - 30) / (count(8, 4) - 1);
      for (final side in const [-5.0, 5.0]) {
        oval(at + along * y + across * side, 2.4, 4, const Color(0xFFFBF3CC), angle + side * 0.08);
      }
    }
  }

  void _pickles(CoverSpec s) {
    _cucumber(const Offset(-38, -2), 57, 0.62);
    _cucumber(const Offset(0, -10), 60, 0.72);
    _cucumberHalf(const Offset(34, 12), 52, 0.55);
    if (s.has(Garnish.dill)) {
      dillSprig(const Offset(-24, -36), count(22, 26).toDouble(), 2.5);
      dillSprig(const Offset(20, 46), count(22, 26).toDouble(), -0.4);
    }
    if (!s.has(Garnish.garlic)) return;
    final garlic = named('garlic');
    ate('garlic');
    for (final p in const [Offset(-20, 46), Offset(40, -38)]) {
      solid(blob(p, count(10, 13).toDouble(), ry: count(8, 10).toDouble(), angle: -0.6), const Color(0xFFF6EBD2), lift: 3, light: 0.4);
      line(blob(p, count(10, 13).toDouble(), ry: count(8, 10).toDouble(), angle: -0.6), alpha(darken(garlic.color, 0.4), 0.5), 1.2);
    }
  }

  // ---- dumplings and stuffed --------------------------------------------------

  /// A crescent dumpling with a pinched edge along the round side.
  void vareniki(Offset at, double s, double angle) {
    const dough = Color(0xFFF1D595);
    const outline = Color(0xFFA9742F);
    final body = Path()
      ..moveTo(-s, s * 0.14)
      ..cubicTo(-s * 0.94, -s * 1.06, s * 0.94, -s * 1.06, s, s * 0.14)
      ..quadraticBezierTo(s * 0.5, s * 0.56, 0, s * 0.52)
      ..quadraticBezierTo(-s * 0.5, s * 0.56, -s, s * 0.14)
      ..close();
    final shape = placed(body, at, angle);
    drop(shape, 7, 0.34);
    final c = math.cos(angle), k = math.sin(angle);
    Offset turned(Offset o) => at + Offset(o.dx * c - o.dy * k, o.dx * k + o.dy * c);
    // The pinched rim: a row of folds along the arc.
    final n = count(9, 6);
    final rim = [
      for (var i = 0; i <= n; i++)
        () {
          final t = i / n, u = 1 - t;
          return Offset(
            u * u * u * -s + 3 * u * u * t * -s * 0.94 + 3 * u * t * t * s * 0.94 + t * t * t * s,
            (u * u * u + t * t * t) * s * 0.14 + 3 * u * t * s * -1.06,
          );
        }(),
    ];
    for (final o in rim) {
      final p = turned(o);
      solid(circlePath(s * (compact ? 0.19 : 0.15), p), const Color(0xFFE4BC70), lift: 0, edge: false, light: 0.35);
      line(circlePath(s * (compact ? 0.19 : 0.15), p), outline, compact ? 2 : 1.4);
    }
    solid(shape, dough, lift: 0, edge: false, light: 0.4, shade: 0.22);
    line(shape, outline, compact ? 3 : 1.8);
    // The seam between the rim and the filled belly.
    final seam = Path()
      ..moveTo(-s * 0.78, s * 0.06)
      ..cubicTo(-s * 0.68, -s * 0.72, s * 0.68, -s * 0.72, s * 0.78, s * 0.06);
    line(placed(seam, at, angle), alpha(outline, 0.75), compact ? 3 : 2);
    final belly = Path()..addOval(Rect.fromCenter(center: Offset(0, s * 0.02), width: s * 1.2, height: s * 0.66));
    final b = placed(belly, at, angle);
    canvas.drawPath(
      b,
      Paint()
        ..shader = ui.Gradient.linear(
          b.getBounds().topLeft,
          b.getBounds().bottomRight,
          const [Color(0xEEFFF6D6), Color(0x22F1D595), Color(0x77B07A30)],
          const [0, 0.5, 1],
        ),
    );
    gloss(at + Offset(-s * 0.28, -s * 0.24), s * 0.24, s * 0.11, 0.75, angle - 0.3);
  }

  void dumplings(CoverSpec s, double r) {
    final ids = {for (final p in s.pieces) p.id};
    final lazy = s.variant == CoverVariant.lazy;
    final cream = s.has(Garnish.sourCream);
    // Golden butter on the plate, under the dumplings.
    final butter = s.backs('butter');
    if (butter) {
      ate('butter');
      stain(const Offset(-6, -4), r * 0.98, const Color(0xFFF2B21E), ids.contains('onion') ? 0.35 : 0.65);
    }
    final places = compact
        ? const [Offset(-20, -32), Offset(30, -8), Offset(-28, 22)]
        : const [Offset(-22, -40), Offset(30, -28), Offset(-40, 2), Offset(6, 5), Offset(-20, 40)];
    const turns = [-0.5, 0.45, -1.15, -0.2, 0.25];
    for (var i = 0; i < places.length; i++) {
      if (lazy) {
        lazyPiece(places[i], count(23, 31).toDouble(), -0.45 + turns[i] * 0.5);
      } else {
        vareniki(places[i], count(30, 39).toDouble(), turns[i]);
      }
    }
    if (ids.contains('onion')) {
      friedOnion(const Offset(-6, -8), r * 0.55);
    } else if (butter) {
      for (final p in scatter(count(4, 2), r * 0.5)) {
        gloss(p, count(5, 8).toDouble(), count(3, 5).toDouble(), 0.6);
        stain(p, 11, const Color(0xFFF5A913), 0.7);
      }
    }
    if (cream) {
      // In its own little bowl so that it does not merge with the dough.
      final at = compact ? const Offset(36, 36) : const Offset(40, 33);
      final size = count(23, 27).toDouble();
      solid(circlePath(size, at), const Color(0xFF52748C), lift: 5, light: 0.3, shade: 0.2);
      dollop(at, size * 0.68, food: 'sour_cream');
    }
    herbs(s, [const Offset(10, -12), if (!compact) const Offset(-30, 16)], 11);
  }

  void stuffed(CoverSpec s, Size area) {
    final sauce = s.variant == CoverVariant.cabbageRolls ? const Color(0xFFC2471F) : const Color(0xFFCB5326);
    final bed = Path()
      ..addRRect(RRect.fromLTRBR(-area.width, -area.height, area.width, area.height, const Radius.circular(19)));
    solid(bed, sauce, lift: 0, edge: false);
    for (final p in scatter(count(14, 4), math.min(area.width, area.height))) {
      stain(p, rnd.range(8, 18), rnd.next() > 0.5 ? const Color(0xFFE5803A) : const Color(0xFFA52F14), 0.7);
    }
    if (s.variant == CoverVariant.cabbageRolls) {
      cabbageRolls(area, sauce);
      if (s.has(Garnish.sourCream)) dollop(const Offset(46, 2), count(13, 18).toDouble(), food: 'sour_cream');
      herbs(s, [const Offset(-2, 2), if (!compact) const Offset(58, -46)], 11);
      return;
    }
    final cols = compact ? 2 : 3;
    var i = 0;
    for (var y = 0; y < 2; y++) {
      for (var x = 0; x < cols; x++, i++) {
        final at = Offset(
          -area.width + (x + 0.5) * 2 * area.width / cols + rnd.range(-3, 3),
          -area.height + (y + 0.5) * 2 * area.height / 2 + rnd.range(-3, 3),
        );
        final size = math.min(area.width / cols, area.height / 2) * 0.92;
        const skins = [Color(0xFFD23C28), Color(0xFFEDB11F), Color(0xFF6E9C34)];
        final skin = skins[i % skins.length];
        solid(blob(at, size, wobble: 0.08, n: 8), skin, lift: 6, light: 0.3, shade: 0.28);
        if (s.backs('bell_pepper')) ate('bell_pepper');
        final meat = s.backs('minced_meat');
        solid(blob(at, size * 0.66, wobble: 0.1, n: 9), meat ? const Color(0xFF9A5A34) : darken(s.base, 0.15),
            lift: 0, light: 0.2);
        if (s.backs('rice')) ate('rice');
        for (final p in scatter(s.backs('rice') ? count(12, 3) : 0, size * 0.52, center: at)) {
          oval(p, 3.6, 2.2, const Color(0xFFF5EBD0), rnd.angle());
        }
        gloss(at + Offset(-size * 0.6, -size * 0.55), size * 0.24, size * 0.11, 0.55);
      }
    }
    if (s.has(Garnish.sourCream)) dollop(const Offset(2, 0), count(15, 20).toDouble(), food: 'sour_cream');
    herbs(s, [const Offset(-4, 4), if (!compact) const Offset(48, -10), if (!compact) const Offset(-50, 8)], 12);
  }
}
