import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'cover_spec.dart';
import 'food_common.dart';
import 'food_special.dart';
import 'food_mains.dart';
import 'paint_kit.dart';
import 'piece_painters.dart';

/// Bread, baking and desserts.
extension BakedFood on Brush {
  // ---- burger -----------------------------------------------------------------

  Path _frill(Offset at, double r, {int n = 26, double depth = 0.1}) => smoothClosed([
        for (var i = 0; i < n; i++)
          at + polar(2 * math.pi * i / n, r * (1 + (i.isEven ? depth : -depth) + rnd.range(-0.04, 0.04))),
      ]);

  /// An open burger: the filling is seen from above, the top bun leans aside.
  void burger(CoverSpec s, Size area) {
    final ids = {for (final p in s.pieces) p.id};
    final lentil = ids.contains('lentils') || ids.contains('chickpeas');
    final breaded = !lentil && (ids.contains('chicken_fillet') || ids.contains('chicken_breast') || ids.contains('hake'));
    canvas.save();
    canvas.scale(math.min(1.0, math.min(area.width / (compact ? 88 : 108), area.height / 82)));
    final at = compact ? const Offset(-12, 8) : const Offset(-32, 4);
    final r = compact ? 66.0 : 68.0;

    // Bottom bun and greens.
    final base = blob(at + const Offset(2, 4), r, wobble: 0.02, n: 16);
    drop(base, 8, 0.3);
    solid(base, const Color(0xFFDFA653), lift: 0, light: 0.3, shade: 0.25);
    if (s.backs('lettuce')) {
      ate('lettuce');
      final lettuce = _frill(at, r * 0.98, depth: compact ? 0.09 : 0.11);
      solid(lettuce, const Color(0xFF86B53F), lift: 2, light: 0.3, shade: 0.18);
    }
    // Tomato peeks out from under the patty.
    if (s.backs('tomato')) ate('tomato');
    for (final o in [if (s.backs('tomato')) ...const [Offset(-0.42, 0.34), Offset(-0.18, -0.52)]]) {
      final t = at + o * r;
      solid(circlePath(r * 0.42, t), const Color(0xFFD63E28), lift: 2, light: 0.2);
      line(circlePath(r * 0.33, t), const Color(0xCCF59A7E), compact ? 4 : 2.6);
    }

    final meat = at + const Offset(4, 2);
    if (lentil) {
      const c = Color(0xFF8E6A2C);
      final patty = blob(meat, r * 0.72, wobble: 0.06, n: 14);
      drop(patty.shift(const Offset(0, 5)), 4, 0.3);
      fill(patty.shift(const Offset(2, 7)), darken(c, 0.4));
      solid(patty, c, lift: 0, light: 0.2, shade: 0.18);
      // Whole lentils and carrot in the crust.
      var i = 0;
      final carrot = s.backs('carrot');
      if (carrot) ate('carrot');
      final tones = [
        const Color(0xFF66702A),
        const Color(0xFFC0943C),
        if (carrot) const Color(0xFFE07A22),
        const Color(0xFF5A4318),
      ];
      for (final p in scatter(count(52, 14), r * 0.64, center: meat, jitter: 0.04)) {
        final size = count(5, 9).toDouble();
        final tone = tones[i++ % tones.length];
        oval(p + const Offset(1, 1.4), size, size * 0.8, const Color(0x553B1D0C));
        oval(p, size, size * 0.8, tone, rnd.angle());
      }
    } else if (breaded) {
      // A ragged golden cutlet, wider than round.
      final patty = smoothClosed([
        for (var i = 0; i < 22; i++)
          meat + polar(2 * math.pi * i / 22, r * (i.isEven ? 0.86 : 0.66) * rnd.range(0.94, 1.06)),
      ]);
      drop(patty.shift(const Offset(0, 5)), 4, 0.3);
      fill(patty.shift(const Offset(2, 7)), const Color(0xFFA05E10));
      solid(patty, const Color(0xFFE8A22E), lift: 0, light: 0.3, shade: 0.18);
      var i = 0;
      for (final p in scatter(count(60, 14), r * 0.66, center: meat)) {
        final size = count(4, 7).toDouble();
        oval(p + const Offset(1, 1.6), size, size * 0.7, const Color(0x77804A12));
        oval(p, size, size * 0.7, i++ % 3 == 0 ? const Color(0xFFC97C14) : const Color(0xFFFFCB5C), rnd.angle());
      }
      // A spoonful of white sauce.
      if (s.backs('white_sauce')) dollop(meat + Offset(-r * 0.14, r * 0.08), r * 0.22, food: 'white_sauce');
    } else {
      const c = Color(0xFF6A3218);
      final patty = blob(meat, r * 0.82, wobble: 0.06, n: 14);
      drop(patty.shift(const Offset(0, 5)), 4, 0.3);
      fill(patty.shift(const Offset(2, 7)), darken(c, 0.45));
      solid(patty, c, lift: 0, light: 0.2, shade: 0.25);
      for (final p in scatter(count(30, 0), r * 0.74, center: meat)) {
        dot(p, rnd.range(1.6, 3.6), rnd.next() > 0.5 ? const Color(0xAAB4682C) : const Color(0xAA2E1206));
      }
      if (ids.contains('cheese')) {
        ate('cheese');
        // A square of cheese with its corners melting over the meat.
        final k = r * 0.57;
        final cheese = Path()
          ..moveTo(-k, -k)
          ..quadraticBezierTo(0, -k * 0.82, k, -k)
          ..quadraticBezierTo(k * 0.84, 0, k * 1.08, k * 1.08)
          ..quadraticBezierTo(0, k * 0.8, -k, k)
          ..quadraticBezierTo(-k * 0.82, 0, -k, -k)
          ..close();
        solid(placed(cheese, meat, 0.5), const Color(0xFFFFC21F), lift: 3, light: 0.3, shade: 0.12);
      }
      const onion = Color(0xFFF3E6EE), skin = Color(0xFF9A5A8A);
      if (s.backs('onion')) {
        ring(meat + Offset(-r * 0.4, r * 0.22), r * 0.22, onion, skin, 0.4, food: 'onion');
        ring(meat + Offset(r * 0.06, -r * 0.4), r * 0.18, onion, skin, 3.6, food: 'onion');
      }
    }

    // The top bun, moved aside.
    final bun = compact ? const Offset(36, -34) : const Offset(60, -14);
    final br = compact ? 44.0 : 52.0;
    final top = blob(bun, br, wobble: 0.025, n: 14);
    drop(top, 12, 0.3);
    solid(top, const Color(0xFFD48A34), lift: 0, light: 0.3, shade: 0.32);
    stain(bun - Offset(br * 0.22, br * 0.26), br * 0.8, const Color(0xFFF8C873), 0.95);
    gloss(bun - Offset(br * 0.42, br * 0.5), br * 0.26, br * 0.13, 0.45);
    if (s.backs('sesame')) ate('sesame');
    for (final p in scatter(s.backs('sesame') ? count(20, 6) : 0, br * 0.66, center: bun, jitter: 0.04)) {
      final a = rnd.angle();
      final size = count(4, 7).toDouble();
      oval(p + const Offset(1, 1.6), size, size * 0.56, const Color(0x77804A12), a);
      oval(p, size, size * 0.56, const Color(0xFFFFF0C8), a);
    }
    canvas.restore();
  }

  // ---- sandwiches ---------------------------------------------------------------

  /// A slice of bread seen from above, [s] is half its width.
  Path _bread(Offset at, double s, double angle, {bool toasted = true}) {
    ate('bread');
    final path = Path()
      ..moveTo(-s, -s * 0.45)
      ..cubicTo(-s * 1.14, -s * 1.12, -s * 0.3, -s * 1.02, 0, -s * 0.94)
      ..cubicTo(s * 0.3, -s * 1.02, s * 1.14, -s * 1.12, s, -s * 0.45)
      ..lineTo(s * 0.95, s * 0.82)
      ..quadraticBezierTo(s * 0.92, s, s * 0.74, s)
      ..lineTo(-s * 0.74, s)
      ..quadraticBezierTo(-s * 0.92, s, -s * 0.95, s * 0.82)
      ..close();
    final shape = placed(path, at, angle);
    drop(shape, 5, 0.28);
    solid(shape, toasted ? const Color(0xFFEFC673) : const Color(0xFFF2DDAE), lift: 0, edge: false, light: 0.28);
    line(shape, const Color(0xFFB9772E), s * 0.13);
    if (toasted && !compact) {
      for (final p in scatter(8, s * 0.7, center: at)) {
        stain(p, rnd.range(5, 11), const Color(0xFFC98228), 0.5);
      }
    }
    return shape;
  }

  void _topping(CoverSpec s, Offset at, double size, double angle, int index) {
    final ids = {for (final p in s.pieces) p.id};
    Offset local(double x, double y) =>
        at + Offset(x * math.cos(angle) - y * math.sin(angle), x * math.sin(angle) + y * math.cos(angle)) * size;
    void cheeseSlice(Color c) {
      ate(ids.contains('cheese') ? 'cheese' : 'processed_cheese');
      final sq = Path()..addRRect(RRect.fromLTRBR(-size * 0.7, -size * 0.66, size * 0.7, size * 0.66, const Radius.circular(5)));
      solid(placed(sq, at, angle + 0.16), c, lift: 2, light: 0.3);
      if (!compact) {
        for (var i = 0; i < 3; i++) {
          dot(local(rnd.range(-0.4, 0.4), rnd.range(-0.4, 0.4)), size * 0.07, darken(c, 0.14));
        }
      }
    }

    if (ids.contains('lettuce')) leaf(local(0.05, 0), size * 1.02, const Color(0xFF86B73E), angle - 0.5, food: 'lettuce');
    if (s.variant == CoverVariant.pizza) {
      if (s.backs('red_sauce')) {
        ate('red_sauce');
        solid(blob(at, size * 0.78, wobble: 0.14), const Color(0xFFC53B20), lift: 0, edge: false);
      }
      if (s.backs('pizza_cheese')) ate('pizza_cheese');
      for (final o in [if (s.backs('pizza_cheese')) ...[local(-0.3, -0.25), local(0.28, 0.2), local(-0.2, 0.4)]]) {
        solid(blob(o, size * 0.34, wobble: 0.2), const Color(0xFFFBF0CC), lift: 1, edge: false, light: 0.4);
        stain(o, size * 0.18, const Color(0xFFE9A83A), 0.7);
      }
    }
    if (ids.contains('boiled_sausage')) {
      for (final o in [local(-0.24, -0.16), local(0.28, 0.24)]) {
        slice(o, size * 0.52, const Color(0xFFEFAB9F), const Color(0xFFCB7468), 'sausages');
      }
    }
    if (ids.contains('ham')) {
      ate('ham');
      for (final o in [local(-0.2, -0.2), local(0.22, 0.18)]) {
        solid(blob(o, size * 0.55, ry: size * 0.45, wobble: 0.2, angle: angle), const Color(0xFFDD8A80), lift: 2, light: 0.28);
        stain(o - const Offset(3, 3), size * 0.26, const Color(0xFFF6BEB2), 0.8);
      }
    }
    if ((ids.contains('cheese') || ids.contains('processed_cheese')) && !ids.contains('lavash')) {
      if (ids.contains('boiled_sausage') || ids.contains('ham')) {
        ate(ids.contains('cheese') ? 'cheese' : 'processed_cheese');
        cube(local(0.34, -0.32), size * 0.26, const Color(0xFFF6C445), angle);
      } else {
        cheeseSlice(const Color(0xFFF6C445));
      }
    }
    if (ids.contains('brynza')) {
      ate('brynza');
      for (final o in [local(-0.3, -0.2), local(0.28, -0.3), local(-0.05, 0.2), local(0.4, 0.3)]) {
        cube(o, size * 0.2, const Color(0xFFFBF7EA), rnd.angle());
      }
    }
    if (s.backs('mushrooms')) {
      // Fried dark beneath, so the slices stand out on the bread.
      stain(at, size * 0.9, const Color(0xFF6E3C12), 0.75);
      for (final o in [local(-0.34, -0.26), local(0.32, -0.3), local(0, 0.04), local(-0.32, 0.38), local(0.36, 0.34)]) {
        mushroom(o, size * 0.34, rnd.angle());
      }
      if (s.backs('onion')) {
        for (final o in [local(0.04, -0.4), local(0.38, 0.04), local(-0.1, 0.5)]) {
          ring(o, size * 0.2, const Color(0xFFE8A82C), const Color(0xFFB0701A), rnd.angle(), food: 'onion');
        }
      }
    }
    if (ids.contains('chicken_breast')) {
      ate('chicken_breast');
      for (final o in [local(-0.3, 0), local(0.15, -0.2), local(0.2, 0.3)]) {
        strip(o, size * 0.5, size * 0.18, const Color(0xFFE3B269), angle - 0.6);
      }
    }
    if (ids.contains('tuna') || ids.contains('crab_sticks')) {
      ate(ids.contains('tuna') ? 'tuna' : 'crab_sticks');
      crumbs(at, size * 0.45, ids.contains('tuna') ? const Color(0xFFC89A7E) : const Color(0xFFF6E7D8));
      if (ids.contains('crab_sticks')) {
        for (final o in [local(-0.2, -0.2), local(0.3, 0.2)]) {
          strip(o, size * 0.3, size * 0.1, const Color(0xFFE05A40), rnd.angle());
        }
      }
    }
    if (ids.contains('bacon')) {
      bacon(local(0, -0.22), size * 0.8, angle - 0.2);
      bacon(local(0.05, 0.28), size * 0.8, angle - 0.15);
    }
    if (ids.contains('herring')) {
      ate('herring');
      for (final o in [local(-0.1, -0.2), local(0.1, 0.22)]) {
        final body = Path()..addRRect(RRect.fromLTRBR(-size * 0.66, -size * 0.17, size * 0.66, size * 0.17, const Radius.circular(8)));
        solid(placed(body, o, angle - 0.35), const Color(0xFFBCABA0), lift: 2, light: 0.35);
        line(placed(Path()..moveTo(-size * 0.58, -size * 0.12)..lineTo(size * 0.58, -size * 0.12), o, angle - 0.35),
            const Color(0xFF66747C), 3);
      }
      if (s.backs('onion')) {
        ring(local(0, 0), size * 0.3, const Color(0xFFF1E3C4), const Color(0xFF9A5A8A), angle, food: 'onion');
      }
    }
    if (ids.contains('banana')) {
      for (final o in [local(-0.3, -0.3), local(0.3, -0.12), local(-0.16, 0.28), local(0.36, 0.42)]) {
        slice(o, size * 0.29, const Color(0xFFF5E2A2), const Color(0xFFE3C572), 'banana');
      }
    }
    if (ids.contains('egg') && !ids.contains('mayonnaise') && s.variant != CoverVariant.frenchToast && !ids.contains('lavash')) {
      friedEgg(at, size * 0.68);
    }
    if (ids.contains('tomato')) {
      final o = local(index.isEven ? 0.3 : -0.28, index.isEven ? 0.26 : -0.2);
      slice(o, size * 0.36, const Color(0xFFE0533C), const Color(0xFFB02A1C), 'tomato');
      for (var i = 0; i < count(5, 0); i++) {
        oval(o + polar(i * 1.26, size * 0.17), 3, 2, const Color(0xFFF6D98A), i * 1.26);
      }
    }
    if (ids.contains('cucumber') || ids.contains('pickled_cucumbers')) {
      for (final o in [local(-0.36, 0.34), local(0.34, -0.34)]) {
        slice(o, size * 0.3, const Color(0xFFD4E6AA), const Color(0xFF4F7A34), 'cucumber');
      }
    }
    if (s.has(Garnish.honey)) {
      drizzle(at, size * 1.4, size * 0.7, const Color(0xFFD38E12), count(4, 6).toDouble(), food: 'honey');
    }
    if (s.has(Garnish.chili)) {
      ate('chili_flakes');
      for (final p in scatter(count(9, 3), size * 0.6, center: at)) {
        dot(p, count(2, 3).toDouble(), const Color(0xFFB72F1A));
      }
    }
    if (s.has(Garnish.dill)) dillSprig(local(0.1, -0.1), size * 0.34, rnd.angle());
  }

  void sandwiches(CoverSpec s, Size area) {
    switch (s.variant) {
      case CoverVariant.croutons:
        ate('bread');
        for (final p in scatter(count(20, 9), area.height * 0.92, jitter: 0.06)) {
          final spread = Offset(p.dx * area.width / area.height * 0.9, p.dy * 0.9);
          cube(spread, count(17, 23).toDouble(), const Color(0xFFE8AC4C), rnd.angle(), crust: const Color(0xFFAC6C22));
        }
        herbs(s, [const Offset(-14, -10), const Offset(20, 18), if (!compact) const Offset(44, -24)], 13);
      case CoverVariant.hotDog:
        for (final dy in const [-36.0, 34.0]) {
          final at = Offset(0, dy);
          final bun = Path()..addRRect(RRect.fromLTRBR(-78, -30, 78, 30, const Radius.circular(30)));
          solid(placed(bun, at, -0.12), const Color(0xFFDE9A45), lift: 6, light: 0.32, shade: 0.25);
          final slit = Path()..addRRect(RRect.fromLTRBR(-70, -13, 70, 13, const Radius.circular(13)));
          solid(placed(slit, at, -0.12), const Color(0xFFF6DCA2), lift: 0, edge: false);
          _sausage(at, 76, -0.12);
          final zig = Path()..moveTo(-60, 0);
          for (var i = 1; i <= 10; i++) {
            zig.lineTo(-60.0 + i * 12, i.isOdd ? -6 : 6);
          }
          if (s.backs('ketchup')) {
            ate('ketchup');
            line(placed(zig, at, -0.12), const Color(0xFFC4241A), count(5, 7).toDouble());
          }
          if (!compact) {
            if (s.backs('mustard')) {
              ate('mustard');
              line(placed(zig, at + const Offset(6, 0), -0.12), const Color(0xFFE9B41C), 3);
            }
            for (var i = 0; s.backs('pickled_cucumbers') && i < 3; i++) {
              slice(at + Offset(-40.0 + i * 40, -14.0 + i * -4), 10, const Color(0xFFC4C872), const Color(0xFF6E7A2C), 'pickled_cucumbers');
            }
          }
        }
      case CoverVariant.canape:
        final cols = compact ? 2 : 3;
        for (var y = 0; y < 2; y++) {
          for (var x = 0; x < cols; x++) {
            final at = Offset(
              -area.width * 0.9 + (x + 0.5) * 1.8 * area.width / cols + rnd.range(-4, 4),
              -area.height * 0.85 + (y + 0.5) * 1.7 * area.height / 2 + rnd.range(-4, 4),
            );
            final size = count(27, 33).toDouble();
            if (s.backs('bread')) ate('bread');
            solid(circlePath(size, at), const Color(0xFFDDA95C), lift: 5);
            if (s.backs('grated_cheese')) {
              ate('grated_cheese');
              cube(at, size * 0.6, const Color(0xFFF6C445), rnd.range(-0.3, 0.3));
            }
            if (s.backs('cucumber')) {
              slice(at + const Offset(-2, -3), size * 0.5, const Color(0xFFD4E6AA), const Color(0xFF4F7A34), 'cucumber');
            }
            line(Path()..moveTo(at.dx - 2, at.dy - 3)..lineTo(at.dx + size * 0.8, at.dy - size * 0.9), const Color(0xFF9A6A3A), 3.4);
          }
        }
      case CoverVariant.baguette:
        for (var i = 0; i < count(3, 2); i++) {
          final at = Offset((i - count(1, 0)) * 16.0, -48.0 + i * count(48, 76) + count(0, 10));
          final body = blob(at, count(76, 74).toDouble(), ry: count(25, 33).toDouble(), wobble: 0.04, n: 14, angle: -0.26);
          drop(body, 5, 0.28);
          ate('bread');
          solid(body, const Color(0xFFB9752C), lift: 0, edge: false);
          solid(blob(at, count(66, 64).toDouble(), ry: count(18, 24).toDouble(), wobble: 0.05, n: 14, angle: -0.26),
              const Color(0xFFF2D595), lift: 0, edge: false);
          var k = 0;
          for (final dx in const [-42.0, -12.0, 18.0, 46.0]) {
            final o = at + Offset(dx, -dx * 0.27);
            final ids = {for (final p in s.pieces) p.id};
            if (ids.contains('bacon') && k.isOdd) {
              bacon(o, 20, 1.0);
            } else if (s.backs('tomato')) {
              wedge(o, count(13, 17).toDouble(), const Color(0xFFD9442F), const Color(0xFFB02A1C), rnd.angle(),
                  food: 'tomato', seeds: true);
            }
            if (k.isEven) {
              if (ids.contains('lettuce')) {
                leaf(o + const Offset(12, -2), 13, const Color(0xFF86B73E), rnd.angle(), food: 'lettuce');
              } else if (s.has(Garnish.parsley)) {
                parsleyLeaf(o + const Offset(10, -4), count(8, 12).toDouble(), rnd.angle());
              }
            }
            k++;
          }
        }
      default:
        final big = compact;
        final places = big
            ? const [Offset(-32, -22), Offset(28, 20)]
            : (area.width > 90 ? const [Offset(-56, -14), Offset(2, 22), Offset(58, -20)] : const [Offset(-36, -26), Offset(32, 20)]);
        final size = big ? 50.0 : 38.0;
        const angles = [-0.24, 0.12, 0.3];
        final fried = s.variant == CoverVariant.frenchToast;
        final hole = s.pieces.any((p) => p.id == 'egg') && !s.pieces.any((p) => p.id == 'mayonnaise');
        for (var i = 0; i < places.length; i++) {
          final shape = _bread(places[i], size, angles[i], toasted: true);
          if (fried) {
            fill(shape, const Color(0x66E9A01E));
            stain(places[i] - const Offset(8, 8), size * 0.6, const Color(0xFFFFE08A), 0.7);
            if (!compact && s.backs('sugar')) {
              ate('sugar');
              for (final p in scatter(16, size * 0.7, center: places[i])) {
                dot(p, 1.6, const Color(0xCCFFFFFF));
              }
            }
            continue;
          }
          _topping(s, places[i], size * (hole ? 1.05 : 1), angles[i], i);
        }
        if (fried && s.backs('frozen_berries')) {
          berry(const Offset(48, 44), count(11, 14).toDouble(), const Color(0xFF8B2350), food: 'frozen_berries');
          berry(const Offset(64, 30), count(9, 12).toDouble(), const Color(0xFF47356B), food: 'frozen_berries');
        }
    }
  }

  void _sausage(Offset at, double len, double angle) {
    final path = Path()
      ..moveTo(-len, 0)
      ..quadraticBezierTo(0, -6, len, 0);
    ate('sausages');
    final p = placed(path, at, angle);
    line(p.shift(const Offset(2, 4)), const Color(0x443B1D0C), 18);
    line(p, const Color(0xFFA2402A), 18);
    line(p.shift(const Offset(-1, -2)), const Color(0xFFC9664A), 11);
    line(p.shift(const Offset(-2, -4)), const Color(0x99F4A684), 3);
  }

  // ---- rolls -------------------------------------------------------------------

  /// A cut roll seen from the cut side: a spiral with filling.
  void _rollSlice(Offset at, double r, Color skin, Color inside, List<Color> filling) {
    solid(blob(at, r, wobble: 0.05, n: 12), skin, lift: 6, light: 0.25, shade: 0.22);
    solid(blob(at, r * 0.84, wobble: 0.05, n: 12), inside, lift: 0, edge: false, light: 0.3);
    var i = 0;
    for (final p in scatter(count(10, 5), r * 0.72, center: at)) {
      final c = filling[i++ % filling.length];
      solid(blob(p, r * count(17, 26) / 100, wobble: 0.25, n: 7, angle: rnd.angle()), c, lift: 0, edge: false, light: 0.25);
    }
    final spiral = Path();
    final turn = rnd.angle();
    for (var k = 0; k <= 40; k++) {
      final t = k / 40;
      final p = at + polar(turn + t * 11, r * (0.12 + 0.74 * t));
      k == 0 ? spiral.moveTo(p.dx, p.dy) : spiral.lineTo(p.dx, p.dy);
    }
    line(spiral.shift(const Offset(1, 1.6)), const Color(0x443B1D0C), r * 0.1);
    line(spiral, lighten(skin, 0.3), r * 0.1);
  }

  void rolls(CoverSpec s, Size area) {
    final ids = {for (final p in s.pieces) p.id};
    final eggplant = ids.contains('eggplant');
    final meatRoll = !ids.contains('lavash') && !ids.contains('tortilla') && ids.contains('chicken_breast');
    final skin = eggplant ? const Color(0xFF6B3A52) : (meatRoll ? const Color(0xFFD48E32) : const Color(0xFFE6B765));
    final inside = eggplant ? const Color(0xFFE6CF98) : (meatRoll ? const Color(0xFFEFD6A8) : const Color(0xFFF8E9C4));
    final filling = [
      for (final p in s.pieces)
        if (p.id != 'lavash' && p.id != 'tortilla' && p.id != 'egg' && p.id != 'eggplant' && p.id != 'chicken_breast') p.color,
      if (ids.contains('chicken_breast') && !meatRoll) const Color(0xFFD99E50),
    ];
    if (filling.isEmpty) filling.add(darken(s.base, 0.1));
    for (final p in s.pieces) {
      if (!const {'lavash', 'tortilla', 'egg', 'eggplant'}.contains(p.id)) ate(p.id);
    }
    if (s.has(Garnish.dill)) {
      ate('dill');
      filling.add(const Color(0xFF5C8A38));
    }
    final places = compact
        ? const [Offset(-34, -28), Offset(34, -4), Offset(-20, 36)]
        : const [Offset(-62, -30), Offset(-2, -36), Offset(60, -28), Offset(-34, 30), Offset(30, 32)];
    for (final p in places) {
      _rollSlice(p, count(31, 36).toDouble(), skin, inside, filling);
    }
    herbs(s, [const Offset(78, 36), if (!compact) const Offset(-84, 40)], 14);
  }

  // ---- pie, loaf, cookies, buns ----------------------------------------------------

  void pie(CoverSpec s, Size area) {
    final pumpkin = s.pieces.any((p) => p.id == 'pumpkin');
    final apple = s.pieces.any((p) => p.id == 'apple');
    final r = math.min(area.width, area.height) * (compact ? 1.04 : 0.98);
    final at = compact ? Offset.zero : const Offset(-8, 0);
    final top = pumpkin ? const Color(0xFFE8892A) : const Color(0xFFE9AE48);
    const cutFrom = -0.45, cutSweep = 0.85;
    const mid = cutFrom + cutSweep / 2;

    Path sector(Offset c, double from, double sweep, double radius) => Path()
      ..moveTo(c.dx, c.dy)
      ..arcTo(Rect.fromCircle(center: c, radius: radius), from, sweep, false)
      ..close();

    void part(Path shape, Offset c) {
      drop(shape, 7, 0.3);
      solid(shape, const Color(0xFFD99A45), lift: 0, light: 0.3, shade: 0.2);
      canvas.save();
      canvas.clipPath(shape);
      fill(circlePath(r * 0.85, c), top);
      stain(c - Offset(r * 0.25, r * 0.28), r * 0.8, pumpkin ? const Color(0xFFF6B050) : const Color(0xFFF8D782), 0.85);
      stain(c + Offset(r * 0.3, r * 0.35), r * 0.7, const Color(0xFFB5681A), 0.6);
      if (apple) {
        ate('apple');
        // A fan of apple slices around the middle.
        const n = 13;
        for (var i = 0; i < n; i++) {
          final a = i * 2 * math.pi / n + 0.2;
          if (compact && i.isOdd) continue;
          _appleSlice(c + polar(a, r * 0.54), r * (compact ? 0.3 : 0.24), a + 0.5);
        }
        for (var i = 0; i < 5; i++) {
          final a = i * 2 * math.pi / 5;
          _appleSlice(c + polar(a, r * 0.2), r * 0.19, a + 0.7);
        }
      }
      if (!compact) {
        for (var i = 0; i < 46; i++) {
          final a = i * 2 * math.pi / 46;
          dot(c + polar(a, r * 0.93), r * 0.045, i.isEven ? const Color(0xFFC07E2C) : const Color(0xFFF0BC68));
        }
      }
      if (s.has(Garnish.sugar)) {
        ate('sugar');
        for (final p in scatter(count(120, 12), r * 0.8, center: c)) {
          dot(p, rnd.range(0.7, count(2, 3).toDouble()), const Color(0xE6FFFDF6));
        }
      }
      canvas.restore();
    }

    final rest = sector(at, cutFrom + cutSweep, 2 * math.pi - cutSweep, r);
    part(rest, at);
    final shift = at + polar(mid, compact ? 14 : 29);
    part(sector(shift, cutFrom, cutSweep, r), shift);
    // The cut sides show the crumb.
    for (final a in [cutFrom, cutFrom + cutSweep]) {
      line(Path()..moveTo(shift.dx, shift.dy)..lineTo((shift + polar(a, r)).dx, (shift + polar(a, r)).dy), const Color(0xFFF8E2A8), 5);
      line(Path()..moveTo(at.dx, at.dy)..lineTo((at + polar(a, r)).dx, (at + polar(a, r)).dy), const Color(0xFFF2D48E), 4);
    }
    if (pumpkin && s.backs('cream_swirl')) {
      dollop(at + Offset(-r * 0.3, r * 0.2), count(13, 17).toDouble(), food: 'cream_swirl');
    }
  }

  void _appleSlice(Offset at, double s, double angle) {
    final body = Path()
      ..moveTo(-s, s * 0.2)
      ..quadraticBezierTo(0, -s * 0.85, s, s * 0.2)
      ..quadraticBezierTo(0, -s * 0.12, -s, s * 0.2)
      ..close();
    solid(placed(body, at, angle), const Color(0xFFFBE4AA), lift: 3, edge: false, light: 0.3);
    final skin = Path()
      ..moveTo(-s, s * 0.2)
      ..quadraticBezierTo(0, -s * 0.85, s, s * 0.2);
    line(placed(skin, at, angle), const Color(0xFFB8452C), s * 0.14);
  }

  void loaf(CoverSpec s, Size area) {
    final banana = s.pieces.any((p) => p.id == 'banana');
    Path slab(Offset at, double w, double h, double angle) => placed(
          Path()
            ..moveTo(-w, -h * 0.4)
            ..cubicTo(-w * 1.14, -h * 1.15, w * 1.14, -h * 1.15, w, -h * 0.4)
            ..lineTo(w * 0.94, h * 0.82)
            ..quadraticBezierTo(w * 0.9, h, w * 0.72, h)
            ..lineTo(-w * 0.72, h)
            ..quadraticBezierTo(-w * 0.9, h, -w * 0.94, h * 0.82)
            ..close(),
          at,
          angle,
        );
    void cut(Offset at, double w, double angle) {
      final shape = slab(at, w, w * 1.05, angle);
      drop(shape, 7, 0.3);
      solid(shape, const Color(0xFFE9B960), lift: 0, edge: false, light: 0.35);
      line(shape, const Color(0xFF9A5418), w * 0.14);
      canvas.save();
      canvas.clipPath(shape);
      for (final p in scatter(count(34, 6), w, center: at)) {
        oval(p, rnd.range(1.5, 3.4), rnd.range(1, 2.4), const Color(0x66A66818), rnd.angle());
      }
      stain(at, w * 0.7, const Color(0xFFFBDD96), 0.6);
      canvas.restore();
      if (s.has(Garnish.nuts)) {
        for (final p in scatter(count(3, 2), w * 0.5, center: at)) {
          walnut(p, count(8, 12).toDouble(), rnd.angle());
        }
      }
    }

    if (compact) {
      cut(const Offset(-24, -12), 42, -0.3);
      cut(const Offset(24, 14), 42, 0.05);
    } else {
      // The rest of the loaf and two cut slices.
      final crust = Path()..addRRect(RRect.fromLTRBR(-104, -54, -30, 54, const Radius.circular(20)));
      solid(crust, const Color(0xFFA8611F), lift: 7, light: 0.3, shade: 0.25);
      for (final x in const [-86.0, -66.0, -48.0]) {
        line(Path()..moveTo(x, -34)..quadraticBezierTo(x + 9, 0, x, 34), const Color(0x99D99440), 5);
      }
      cut(const Offset(6, -6), 34, -0.16);
      cut(const Offset(56, 12), 34, 0.14);
      if (banana) {
        slice(const Offset(86, -48), 15, const Color(0xFFF5E2A2), const Color(0xFFE3C572), 'banana');
        slice(const Offset(64, -56), 14, const Color(0xFFF5E2A2), const Color(0xFFE3C572), 'banana');
      }
    }
  }

  void cookies(CoverSpec s, Size area) {
    final oats = s.pieces.any((p) => p.id == 'oats');
    final places = compact
        ? const [Offset(-32, -26), Offset(32, -10), Offset(-10, 34)]
        : const [Offset(-62, -30), Offset(2, -38), Offset(62, -24), Offset(-34, 30), Offset(32, 32)];
    for (final at in places) {
      final size = count(33, 38).toDouble();
      if (oats) ate('oats');
      final path = blob(at, size, wobble: oats ? 0.09 : 0.03, n: 14);
      solid(path, oats ? const Color(0xFFD99A45) : const Color(0xFFEDBB62), lift: 6, light: 0.3, shade: 0.22);
      line(path, const Color(0xAAA8661C), 2.4);
      stain(at - Offset(size * 0.25, size * 0.3), size * 0.66, const Color(0xFFF8D58A), 0.8);
      if (oats && !compact) {
        for (final p in scatter(16, size * 0.76, center: at)) {
          oval(p, 5, 3, const Color(0xCCF2D59A), rnd.angle());
        }
      }
      if (s.has(Garnish.raisins)) {
        for (final p in scatter(count(5, 3), size * 0.62, center: at)) {
          berry(p, count(5, 8).toDouble(), const Color(0xFF53291A), food: 'raisins');
        }
      } else if (!compact && s.backs('sugar')) {
        ate('sugar');
        for (final p in scatter(26, size * 0.66, center: at)) {
          dot(p, 1.3, const Color(0xEEFFFBF0));
        }
      }
    }
  }

  void buns(CoverSpec s, Size area) {
    final bagel = s.variant == CoverVariant.filled;
    final sausage = s.variant == CoverVariant.sausages;
    if (sausage) {
      for (var i = 0; i < count(4, 3); i++) {
        final at = Offset((i - count(3, 2) / 2) * count(46, 54).toDouble(), i.isEven ? -6 : 6);
        _sausage(at, count(58, 62).toDouble(), 1.3);
        for (var k = -2; k <= 2; k++) {
          final o = at + polar(1.3, k * 18.0);
          final wrap = Path()..addRRect(RRect.fromLTRBR(-7, -18, 7, 18, const Radius.circular(7)));
          solid(placed(wrap, o, 1.3 + 0.25), const Color(0xFFE4A046), lift: 2, light: 0.35, shade: 0.2);
        }
      }
      return;
    }
    final places = compact
        ? const [Offset(-32, -26), Offset(32, -8), Offset(-12, 34)]
        : const [Offset(-60, -28), Offset(2, -34), Offset(62, -26), Offset(-32, 30), Offset(32, 32)];
    for (final at in places) {
      final size = count(33, 38).toDouble();
      final body = blob(at, size, wobble: 0.04, n: 12);
      drop(body, 7, 0.3);
      solid(body, const Color(0xFFD58A30), lift: 0, light: 0.3, shade: 0.28);
      stain(at - Offset(size * 0.22, size * 0.26), size * 0.72, const Color(0xFFF6C468), 0.9);
      gloss(at - Offset(size * 0.36, size * 0.42), size * 0.22, size * 0.12, 0.5);
      if (bagel) {
        solid(blob(at, size * 0.28, wobble: 0.08), const Color(0xFF9A5A22), lift: 0, edge: false);
      } else if (!compact) {
        // Garlic and herbs on top of the buns, whichever the recipe has.
        final herb = s.has(Garnish.dill) ? 'dill' : (s.has(Garnish.parsley) ? 'parsley' : null);
        final bits = [
          if (herb != null) const Color(0xFF4F7A34),
          if (s.has(Garnish.garlic)) const Color(0xFFFFF0C8),
        ];
        if (herb != null) ate(herb);
        if (s.has(Garnish.garlic)) ate('garlic');
        for (final p in scatter(bits.isEmpty ? 0 : 8, size * 0.6, center: at)) {
          oval(p, 3.2, 2, bits[rnd.below(bits.length)], rnd.angle());
        }
      }
    }
  }

  // ---- casserole and dessert -------------------------------------------------------

  void casserole(CoverSpec s, Size area) {
    final ids = {for (final p in s.pieces) p.id};
    final lasagna = ids.contains('lasagna_sheets') || s.pieces.any((p) => p.id == 'minced_meat') && ids.contains('milk') && !ids.contains('potato');
    final sweet = s.has(Garnish.sugar);
    var top = const Color(0xFFEDB243);
    if (sweet || ids.contains('cottage_cheese')) top = const Color(0xFFF0C25A);
    if (ids.contains('eggplant')) top = const Color(0xFFD94A2C);
    final w = area.width, h = area.height;
    final body = Path()..addRRect(RRect.fromLTRBR(-w, -h, w, h, const Radius.circular(19)));
    solid(body, lasagna ? const Color(0xFFB43A1C) : darken(top, 0.14), lift: 0, edge: false);
    final crust = Path()..addRRect(RRect.fromLTRBR(-w + 7, -h + 7, w - 7, h - 7, const Radius.circular(14)));
    solid(crust, top, lift: 0, edge: false, light: 0.3);
    canvas.save();
    canvas.clipPath(crust);
    if (ids.contains('eggplant')) {
      for (var y = 0; y < 2; y++) {
        for (var x = 0; x < 3; x++) {
          final at = Offset(-w + (x + 0.5) * w * 2 / 3 + (y * 12 - 6), -h + (y + 0.5) * h);
          slice(at, math.min(w / 3, h / 2) * 0.92, const Color(0xFFE6CF98), const Color(0xFF55284A), 'eggplant');
          if (s.backs('tomato')) {
            slice(at + const Offset(18, 6), 19, const Color(0xFFE0533C), const Color(0xFFB02A1C), 'tomato');
          }
        }
      }
    }
    for (final p in scatter(count(26, 9), math.max(w, h))) {
      final spread = Offset(p.dx, p.dy * h / w);
      stain(spread, rnd.range(10, 23), rnd.next() > 0.45 ? const Color(0xFFB8641A) : const Color(0xFFFFE69A), rnd.range(0.55, 0.9));
    }
    canvas.restore();
    if (ids.contains('broccoli')) {
      for (final p in scatter(count(10, 5), h * 0.86)) {
        final spread = Offset(p.dx * w / h, p.dy);
        floret(spread, count(14, 20).toDouble(), const Color(0xFF5E8C3A), rnd.angle());
        stain(spread + const Offset(4, 8), 15, const Color(0xFFFFD96A), 0.9);
      }
    }
    // Cut into squares; one portion is lifted out.
    final cols = compact ? 2 : 3;
    final cw = w * 2 / cols;
    for (var i = 1; i < cols; i++) {
      final x = -w + cw * i;
      line(Path()..moveTo(x, -h + 4)..lineTo(x, h - 4), const Color(0xAA7A3A0C), 3);
      line(Path()..moveTo(x + 3, -h + 4)..lineTo(x + 3, h - 4), const Color(0x99FFE9A8), 2);
    }
    line(Path()..moveTo(-w + 4, 0)..lineTo(w - 4, 0), const Color(0xAA7A3A0C), 3);
    line(Path()..moveTo(-w + 4, 3)..lineTo(w - 4, 3), const Color(0x99FFE9A8), 2);
    final square = Rect.fromLTRB(w - cw + 4, 4, w - 6, h - 6);
    fill(Path()..addRect(square), const Color(0x773B1406));
    final lifted = Path()..addRRect(RRect.fromRectAndRadius(square.shift(const Offset(-6, -8)), const Radius.circular(7)));
    solid(lifted, top, lift: 9, light: 0.35);
    final side = square.shift(const Offset(-6, -8));
    line(Path()..moveTo(side.left + 3, side.bottom - 3)..lineTo(side.right - 3, side.bottom - 3),
        lasagna ? const Color(0xFFB43A1C) : const Color(0xFFF8E6B0), 6);
    stain(side.center - const Offset(8, 6), 18, const Color(0xFFB8641A), 0.8);
    stain(side.center + const Offset(12, 6), 14, const Color(0xFFFFE69A), 0.8);
    if (sweet) {
      ate('sugar');
      for (final p in scatter(count(90, 12), h)) {
        dot(Offset(p.dx * w / h, p.dy), rnd.range(0.8, count(2, 3).toDouble()), const Color(0xE6FFFDF6));
      }
    } else {
      herbs(s, [const Offset(-30, -26), const Offset(14, 14), if (!compact) const Offset(52, -30)], 12);
    }
  }

  void dessert(CoverSpec s, double r, Size area) {
    switch (s.variant) {
      case CoverVariant.apples:
        final places = compact
            ? const [Offset(-36, -24), Offset(36, -8), Offset(-8, 32)]
            : const [Offset(-62, -26), Offset(2, -30), Offset(62, -20), Offset(-32, 32), Offset(36, 34)];
        stain(Offset.zero, area.height, const Color(0xFFC9801A), 0.5);
        for (final at in places) {
          final size = count(34, 38).toDouble();
          ate('apple');
          solid(blob(at, size, wobble: 0.05, n: 12), const Color(0xFFC0472C), lift: 7, light: 0.3, shade: 0.3);
          stain(at - Offset(size * 0.3, size * 0.3), size * 0.7, const Color(0xFFF0A04A), 0.85);
          if (s.backs('cottage_cheese')) {
            curdCrumbs(at, size * 0.56);
          } else {
            solid(blob(at, size * 0.52, wobble: 0.1), const Color(0xFF8A4A18), lift: 0, light: 0.3);
          }
          for (final p in scatter(count(5, 2), size * 0.3, center: at)) {
            if (s.has(Garnish.nuts)) walnut(p, count(7, 11).toDouble(), rnd.angle());
          }
          for (final p in scatter(s.has(Garnish.raisins) ? count(3, 0) : 0, size * 0.3, center: at)) {
            berry(p, 5, const Color(0xFF53291A), food: 'raisins');
          }
          gloss(at - Offset(size * 0.6, size * 0.5), size * 0.2, size * 0.11, 0.55);
        }
        if (s.has(Garnish.honey)) drizzle(Offset.zero, area.width * 1.4, 34, const Color(0xFFD38E12), 5, food: 'honey');
      case CoverVariant.layered:
        layeredDessert(s);
      case CoverVariant.pudding:
        chocolatePudding(s, r);
      case CoverVariant.kissel:
        kissel(s, r);
      case CoverVariant.sorbet:
        sorbet(s, r);
      case CoverVariant.curd:
        curdBowl(s, r);
      case CoverVariant.balls:
        sweetBalls(s, r);
      default:
        final cocoa = s.has(Garnish.cocoa);
        final cream = cocoa ? const Color(0xFFF6E7C2) : Color.lerp(s.base, const Color(0xFFF8F0D8), 0.6)!;
        solid(circlePath(r), cream, lift: 0, edge: false);
        for (var i = 0; i < 3; i++) {
          final arc = Path()..addArc(Rect.fromCircle(center: Offset.zero, radius: r * (0.72 - i * 0.2)), i * 2.3, 2.6);
          line(arc, lighten(cream, 0.5), r * 0.1);
        }
        if (cocoa) {
          ate('cocoa');
          for (final p in scatter(count(170, 22), r * 0.92)) {
            dot(p, rnd.range(1.2, count(3, 4).toDouble()), rnd.next() > 0.3 ? const Color(0xD96A3A22) : const Color(0x99482414));
          }
        } else if (s.backs('frozen_berries')) {
          for (final p in scatter(count(8, 4), r * 0.45)) {
            berry(p, count(10, 14).toDouble(), const Color(0xFF8B2350), food: 'frozen_berries');
          }
        }
    }
  }
}
