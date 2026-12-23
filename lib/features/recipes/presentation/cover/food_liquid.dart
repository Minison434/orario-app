import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'cover_spec.dart';
import 'food_common.dart';
import 'food_mains.dart';
import 'food_special.dart';
import 'ingredient_colors.dart';
import 'paint_kit.dart';
import 'piece_painters.dart';

/// Soups, porridge, dips and stews.
extension LiquidFood on Brush {
  /// A smooth liquid surface, darker at the walls.
  void liquid(double r, Color base) {
    canvas.drawCircle(
      Offset.zero,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(-r * 0.15, -r * 0.18),
          r * 1.22,
          [lighten(base, 0.12), base, darken(base, 0.2)],
          const [0, 0.6, 1],
        ),
    );
  }

  /// The shadow of the wall on the food and a thin wet reflection.
  void liquidEdge(double r, {bool shine = true}) {
    final rect = Rect.fromCircle(center: Offset.zero, radius: r - 2);
    line(Path()..addArc(rect, math.pi * 0.85, math.pi * 0.8), const Color(0x33200D02), 4);
    if (shine) {
      line(Path()..addArc(rect.deflate(5), math.pi * 0.04, math.pi * 0.34), const Color(0x55FFF6E2), 2.4);
    }
  }

  /// Products in the order they are repeated on the dish: the first ones more often.
  List<CoverPiece> _cycle(List<CoverPiece> list, int n) {
    if (list.isEmpty) return const [];
    const order = [0, 1, 2, 3, 0, 1, 4, 2, 0, 3, 1, 2, 4, 0, 3, 1];
    return [for (var i = 0; i < n; i++) list[order[i % order.length] % list.length]];
  }

  void clearSoup(CoverSpec s, double r) {
    liquid(r, s.base);
    final noodles = s.pieces.where((p) => p.shape == PieceShape.noodle).firstOrNull;
    if (noodles != null) {
      for (final p in scatter(count(16, 5), r * 0.74)) {
        ate(noodles.id);
        curl(p, count(17, 24).toDouble(), Color.lerp(noodles.color, s.base, 0.1)!, rnd.angle());
      }
    }
    final solids = [
      for (final p in s.pieces)
        if (p.shape != PieceShape.noodle && p.shape != PieceShape.grain) p,
    ];
    final grain = s.pieces.where((p) => p.shape == PieceShape.grain).firstOrNull;
    if (grain != null && grain.id == 'lentils') {
      lentilGrains(Offset.zero, r * 0.84, count(52, 12), redLentils);
    } else if (grain != null && !compact) {
      ate(grain.id);
      for (final p in scatter(38, r * 0.86)) {
        oval(p, 3.6, 2.4, Color.lerp(grain.color, s.base, 0.25)!, rnd.angle());
      }
    }
    final n = count(noodles == null ? 19 : 12, noodles == null ? 7 : 4);
    final places = scatter(n, r * 0.8);
    final cycle = _cycle(solids, n);
    for (var i = 0; i < cycle.length; i++) {
      final p = cycle[i];
      // Everything in a soup takes on the colour of the broth.
      // Pale cabbage turns pink in beet soup.
      final soak = p.id == 'cabbage' ? 0.4 : (i % 3 == 0 ? 0.36 : 0.16);
      final soaked = CoverPiece(
        p.id,
        Color.lerp(p.color, s.base, soak)!,
        p.accent == null ? null : Color.lerp(p.accent, s.base, soak),
        p.shape,
      );
      stain(places[i] + const Offset(2, 3), 15, darken(s.base, 0.4), 0.35);
      final size = count(11, 16).toDouble() * rnd.range(0.85, 1.15);
      // Shreds are thin: drawn longer so that they are seen.
      piece(soaked, places[i], p.shape == PieceShape.strip ? size * 1.25 : size);
    }
    if (!compact) {
      for (final p in scatter(9, r * 0.82)) {
        final d = rnd.range(1.6, 3.8);
        dot(p, d, const Color(0x40FFD873));
        line(circlePath(d, p), const Color(0x80FFE9A8), 0.7);
      }
    }
    if (s.pieces.any((p) => p.id == 'beet')) _beetSoupTop(s, r);
    liquidEdge(r);
    if (s.has(Garnish.sourCream)) {
      const at = Offset(12, -6);
      final size = count(23, 28).toDouble();
      // A streak of cream melting into the broth.
      final tail = Path()..addArc(Rect.fromCircle(center: at, radius: size * 1.35), 0.5, 2.3);
      line(tail, const Color(0x55FBF3E6), size * 0.34);
      line(tail.shift(const Offset(-2, -3)), const Color(0x40FFFFFF), size * 0.14);
      dollop(at, size, food: 'sour_cream');
      herbs(s, [at + const Offset(-8, 2), at + const Offset(12, 10), if (!compact) const Offset(-34, 30)], 12);
    } else {
      herbs(s, [const Offset(14, -12), const Offset(-18, 22), if (!compact) const Offset(30, 28)], 11);
    }
  }

  /// Red on red is lost: ribbons of cabbage and bright beet sticks on top.
  void _beetSoupTop(CoverSpec s, double r) {
    ate('beet');
    if (s.pieces.any((p) => p.id == 'cabbage')) {
      ate('cabbage');
      for (final p in scatter(count(9, 4), r * 0.72)) {
        final a = rnd.angle();
        stain(p + const Offset(3, 4), 17, darken(s.base, 0.5), 0.6);
        strip(p, count(19, 27).toDouble(), count(7, 12).toDouble(), const Color(0xFFF2C9B4), a);
      }
    }
    for (final p in scatter(count(12, 5), r * 0.68)) {
      final a = rnd.angle(), len = count(15, 23).toDouble(), w = count(7, 12).toDouble();
      final stick = Path()..addRRect(RRect.fromLTRBR(-len, -w / 2, len, w / 2, const Radius.circular(2)));
      final shape = placed(stick, p, a);
      solid(shape, const Color(0xFFD62F62), lift: 3, edge: false, light: 0.3, shade: 0.25);
      line(shape, const Color(0xCC4A0A22), count(1, 2).toDouble());
    }
  }

  void creamSoup(CoverSpec s, double r) {
    liquid(r, s.base);
    if (!compact) {
      for (final p in scatter(14, r * 0.8)) {
        stain(p, rnd.range(7, 15), rnd.next() > 0.5 ? lighten(s.base, 0.2) : darken(s.base, 0.1), 0.5);
      }
    }
    liquidEdge(r);
    // The swirl of cream: a spiral that thins out.
    final turn = rnd.angle();
    Offset at(double t) => polar(turn + t * 7.6, r * (0.06 + 0.56 * t));
    const steps = 46;
    final swirled = s.has(Garnish.creamSwirl);
    if (swirled) ate('cream_swirl');
    for (var i = 0; swirled && i < steps; i++) {
      final t = i / steps;
      final seg = Path()
        ..moveTo(at(t).dx, at(t).dy)
        ..lineTo(at((i + 1) / steps).dx, at((i + 1) / steps).dy);
      line(seg, const Color(0xFFFFF4DC), count(10, 14) * math.sin(math.pi * (0.08 + t * 0.9)));
    }
    if (s.has(Garnish.croutons)) {
      ate('bread');
      for (final p in scatter(count(8, 3), r * 0.34, center: const Offset(14, 12))) {
        cube(p, count(7, 11).toDouble(), const Color(0xFFDDA04A), rnd.angle(), crust: const Color(0xFFAC6C22));
      }
    }
    final floret = s.pieces.where((p) => p.shape == PieceShape.floret).firstOrNull;
    if (floret != null) {
      void one(Offset at, double size, double angle) => floret.id == 'cauliflower'
          ? cauliflowerHead(at, size, floret.color)
          : this.floret(at, size, floret.color, angle);
      one(const Offset(-26, 22), count(12, 17).toDouble(), -0.5);
      if (!compact) one(const Offset(-6, 36), 9, 0.8);
    }
    herbs(s, [const Offset(-20, -18)], 15);
    if (!compact && s.backs('oil')) {
      ate('oil');
      for (final p in scatter(12, r * 0.75)) {
        dot(p, rnd.range(1.2, 2.6), const Color(0x99D99A1E));
      }
    }
  }

  void porridge(CoverSpec s, double r) {
    liquid(r, s.base);
    final grain = s.pieces.where((p) => p.shape == PieceShape.grain).firstOrNull?.color ?? darken(s.base, 0.15);
    if (s.pieces.any((p) => p.shape == PieceShape.grain)) {
      ate(s.pieces.firstWhere((p) => p.shape == PieceShape.grain).id);
    }
    if (!compact) {
      var i = 0;
      for (final p in scatter(190, r * 0.93, jitter: 0.04)) {
        final a = rnd.angle();
        oval(p + const Offset(0.7, 1), 3.8, 2.4, alpha(darken(s.base, 0.35), 0.25), a);
        final pale = s.backs('cocoa') ? 0.18 : 0.45;
        oval(p, 3.8, 2.4, i.isEven ? lighten(s.base, pale) : Color.lerp(s.base, grain, s.backs('cocoa') ? 0.25 : 0.55)!, a);
        i++;
      }
    } else {
      for (final p in scatter(9, r * 0.8)) {
        stain(p, 13, lighten(s.base, 0.35), 0.8);
      }
    }
    liquidEdge(r, shine: false);
    _porridgeMeat(s, r);
    // Toppings keep to their own places.
    final fruit = s.pieces
        .where((p) => const {'apple', 'banana', 'pumpkin', 'frozen_berries'}.contains(p.id))
        .firstOrNull;
    if (fruit != null) _fruit(fruit, const Offset(20, -22), r);
    if (s.has(Garnish.berries) && fruit?.id != 'frozen_berries') {
      for (final p in scatter(count(6, 3), 22, center: const Offset(24, -20))) {
        berry(p, count(8, 12).toDouble(), const Color(0xFF8B2350), food: 'frozen_berries');
      }
    }
    final jam = s.backs('jam');
    if (jam) dollop(const Offset(24, -20), count(14, 19).toDouble(), food: 'jam', c: const Color(0xFF8E1F30));
    if (s.has(Garnish.nuts)) {
      for (final p in scatter(count(6, 2), 24, center: const Offset(-24, 20))) {
        walnut(p, count(10, 15).toDouble(), rnd.angle());
      }
    }
    if (s.has(Garnish.raisins) && !compact) {
      for (final p in scatter(9, 30, center: const Offset(14, 30))) {
        berry(p, 5.5, const Color(0xFF5B3224), food: 'raisins');
      }
    }
    if (s.has(Garnish.honey)) {
      drizzle(const Offset(2, 8), r * 1.2, r * 0.5, const Color(0xFFD38E12), count(5, 8).toDouble(), food: 'honey');
    }
    if (s.has(Garnish.butter)) {
      ate('butter');
      final size = count(13, 18).toDouble();
      final at = fruit == null ? const Offset(2, -4) : const Offset(-24, -8);
      stain(at, size * 2.6, const Color(0xFFEFAE22), 0.75);
      cube(at, size, const Color(0xFFF9DB6E), 0.35);
    }
  }

  /// Meat cooked in the pot lies on top, with the vegetables around it.
  void _porridgeMeat(CoverSpec s, double r) {
    final meat = s.pieces.where((p) => p.shape == PieceShape.chunk).firstOrNull;
    if (meat == null) return;
    var i = 0;
    final veg = [
      for (final p in s.pieces)
        if (p.id == 'potato' || p.id == 'carrot') p,
    ];
    for (final p in scatter(veg.isEmpty ? 0 : count(13, 5), r * 0.76)) {
      final v = veg[i++ % veg.length];
      ate(v.id);
      cube(p, count(8, 12).toDouble(), v.color, rnd.angle());
    }
    ate(meat.id);
    if (meat.id == 'chicken_drumsticks') {
      drumstick(const Offset(-6, -26), -0.35, const Color(0xFFB8661F));
      drumstick(const Offset(8, 24), 2.75, const Color(0xFFAC5C1A));
    } else {
      for (final p in scatter(count(6, 4), r * 0.5)) {
        chunk(p, count(14, 19).toDouble(), darken(meat.color, 0.1), rnd.angle());
      }
    }
    herbs(s, [const Offset(36, -22), const Offset(-38, 22), if (!compact) const Offset(14, -4)], 12);
  }

  void _fruit(CoverPiece f, Offset at, double r) {
    switch (f.id) {
      case 'apple':
        for (var i = 0; i < count(5, 3); i++) {
          final a = -1.9 + i * count(36, 62) / 100;
          wedge(polar(a, r * 0.46) + const Offset(-4, 4), count(17, 22).toDouble(), f.color, f.accent!, a - math.pi / 2,
              food: f.id);
        }
      case 'banana':
        for (var i = 0; i < count(6, 3); i++) {
          final a = -2.0 + i * count(36, 66) / 100;
          slice(polar(a, r * 0.52), count(13, 19).toDouble(), f.color, f.accent!, 'banana');
        }
      case 'pumpkin':
        for (final p in scatter(count(8, 4), 26, center: at)) {
          ate(f.id);
          cube(p, count(9, 13).toDouble(), f.color, rnd.angle());
        }
      default:
        for (final p in scatter(count(9, 4), 28, center: at)) {
          berry(p, count(8, 12).toDouble(), f.color, food: f.id);
        }
    }
  }

  void dip(CoverSpec s, double r) {
    liquid(r, s.base);
    final turn = rnd.angle();
    final swirl = Path();
    for (var i = 0; i <= 60; i++) {
      final t = i / 60;
      final p = polar(turn + t * 10, r * (0.1 + 0.62 * t));
      i == 0 ? swirl.moveTo(p.dx, p.dy) : swirl.lineTo(p.dx, p.dy);
    }
    line(swirl.shift(const Offset(2, 3)), alpha(darken(s.base, 0.35), 0.35), count(9, 13).toDouble());
    line(swirl.shift(const Offset(-1.5, -2)), alpha(lighten(s.base, 0.5), 0.85), count(7, 11).toDouble());
    if (s.has(Garnish.oil)) {
      ate('oil');
      stain(const Offset(4, 2), r * 0.36, const Color(0xFFD9A01A), 0.95);
    }
    gloss(const Offset(-6, -8), 8, 4, 0.7);
    if (s.backs('spice_flecks') && !compact) ate('spice_flecks');
    for (final p in scatter(s.backs('spice_flecks') ? count(18, 0) : 0, r * 0.66)) {
      oval(p, 2.6, 1.6, const Color(0xCCB5421F), rnd.angle());
    }
    final bean = s.pieces.where((p) => p.shape == PieceShape.bean).firstOrNull;
    if (bean != null) {
      for (final p in scatter(count(5, 3), 15, center: const Offset(8, 4))) {
        this.bean(p, count(8, 12).toDouble(), bean.color, rnd.angle(), food: bean.id);
      }
    }
    herbs(s, [const Offset(-18, 14), if (!compact) const Offset(24, -16)], 12);
    liquidEdge(r, shine: false);
  }

  void stew(CoverSpec s, double r) {
    final sauce = Color.lerp(s.base, const Color(0xFF9A5A26), s.base.computeLuminance() > 0.35 ? 0.3 : 0.1)!;
    liquid(r, sauce);
    if (s.has(Garnish.sourCream) && !compact) {
      ate('sour_cream');
      for (final p in scatter(5, r * 0.6)) {
        stain(p, 24, const Color(0xFFF6E7C8), 0.75);
      }
    }
    final n = count(22, 8);
    final places = scatter(n, r * 0.82);
    final cycle = _cycle(s.pieces, n);
    for (var i = 0; i < cycle.length; i++) {
      stain(places[i] + const Offset(3, 4), 18, darken(sauce, 0.5), 0.45);
      piece(cycle[i], places[i], count(12, 19).toDouble() * rnd.range(0.85, 1.15));
    }
    if (s.backs('lentils')) lentilGrains(Offset.zero, r * 0.82, count(55, 14), redLentils);
    if (!compact) {
      for (final p in scatter(10, r * 0.8)) {
        stain(p, rnd.range(6, 12), sauce, 0.65);
      }
      for (final p in scatter(12, r * 0.75)) {
        gloss(p, 3, 1.4, 0.45);
      }
    }
    liquidEdge(r);
    if (s.has(Garnish.sourCream)) dollop(const Offset(18, -14), count(17, 22).toDouble(), food: 'sour_cream');
    herbs(s, [const Offset(-14, -10), const Offset(22, 20), if (!compact) const Offset(-30, 34)], 11);
  }
}
