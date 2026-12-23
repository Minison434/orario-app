import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'cover_spec.dart';
import 'food_bake.dart';
import 'food_common.dart';
import 'food_liquid.dart';
import 'food_mains.dart';
import 'food_special.dart';
import 'paint_kit.dart';
import 'piece_painters.dart';
import 'prop_painters.dart';
import 'vessel_painters.dart';

/// Draws the cover of a dish from above: cloth, vessel, food and one prop.
class CoverPainter extends CustomPainter {
  const CoverPainter({required this.spec, required this.brightness, this.compact});

  final CoverSpec spec;
  final Brightness brightness;

  /// Forces the thumbnail look; null decides by the size.
  final bool? compact;

  static const compactSide = 80.0;

  bool compactFor(Size size) => compact ?? size.shortestSide <= compactSide;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final small = compactFor(size);
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    paintCloth(canvas, size, spec, brightness, light: !small);

    final layout = VesselLayout.of(spec.vessel, compact: small);
    final glass = spec.vessel == CoverVessel.glass;
    final fillW = small ? 0.92 : 0.9, fillH = small ? 0.92 : (glass ? 0.88 : 0.94);
    final scale = math.min(size.width * fillW / (2 * layout.halfW), size.height * fillH / (2 * layout.halfH));
    final brush = Brush(canvas, CoverRandom(spec.seed), compact: small);
    // Big pictures are set slightly off the middle, like a photo from a book.
    final spare = math.max(0.0, size.width / 2 - layout.halfW * scale);
    final shift = small ? 0.0 : ((spec.seed >> 12) % 5 - 2) * 0.12 * spare;
    var center = Offset(size.width / 2 + shift, size.height / 2);
    // The pan handle points right: keep the pan itself where the eye expects it.
    if (spec.vessel == CoverVessel.pan) {
      center += small ? Offset(-9 * scale, 9 * scale) : Offset(-24 * scale, 0);
    }

    if (!small) _prop(brush, size, center, scale, layout);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    if (glass) {
      _glass(brush);
    } else {
      brush.vessel(spec, layout, brightness);
      _food(brush, layout);
    }
    canvas.restore();
    canvas.restore();
  }

  /// How far the vessel reaches to the left and to the right of its middle.
  (double, double) _reach(VesselLayout layout) => switch (spec.vessel) {
        CoverVessel.pan => (96, 162),
        CoverVessel.glass => (82, spec.variant == CoverVariant.mug ? 108 : 82),
        _ => (layout.halfW, layout.halfW),
      };

  /// Distance from [p] (relative to the middle) to the vessel.
  double _clearance(Offset p, VesselLayout layout) {
    double circle(double r) => p.distance - r;
    double box(Rect rect, [double r = 0]) {
      final core = rect.deflate(r);
      final dx = math.max(0.0, math.max(core.left - p.dx, p.dx - core.right));
      final dy = math.max(0.0, math.max(core.top - p.dy, p.dy - core.bottom));
      return math.sqrt(dx * dx + dy * dy) - r;
    }

    final w = layout.halfW, h = layout.halfH;
    return switch (spec.vessel) {
      CoverVessel.bowl || CoverVessel.plate => circle(100),
      CoverVessel.pan => math.min(circle(96), box(const Rect.fromLTRB(80, -30, 162, 12))),
      CoverVessel.pot => math.min(circle(96), box(Rect.fromLTRB(-w, -24, w, 24))),
      CoverVessel.board => box(Rect.fromLTRB(-w + 2, -h + 8, w, h - 3), 20),
      CoverVessel.bakingDish =>
        math.min(box(Rect.fromLTRB(-w + 10, -h, w - 10, h), 30), box(Rect.fromLTRB(-w, -h * 0.42, w, h * 0.42), 12)),
      CoverVessel.glass => spec.variant == CoverVariant.mug
          ? math.min(circle(82), box(const Rect.fromLTRB(58, -30, 108, 30)))
          : circle(82),
    };
  }

  /// The prop is drawn only where it fits whole: inside the picture and clear
  /// of the vessel.
  void _prop(Brush brush, Size size, Offset center, double scale, VesselLayout layout) {
    final p = spec.prop;
    if (p == null) return;
    final place = propPlace(size, center, scale, layout);
    if (place == null) return;
    final canvas = brush.canvas;
    canvas.save();
    canvas.scale(scale);
    canvas.translate(place.at.dx, place.at.dy);
    canvas.scale(place.k);
    final turn = p == CoverProp.bread ? 0.15 : 0.5;
    brush.prop(p, Offset.zero, place.onRight ? -turn : turn);
    canvas.restore();
  }

  /// Radius of the circle a prop is drawn within, shadow included.
  static const propRadius = 42.0;

  /// Where the prop goes, in units; null when there is no room for it.
  ({Offset at, double k, bool onRight})? propPlace(
      Size size, Offset center, double scale, VesselLayout layout) {
    final w = size.width / scale, h = size.height / scale;
    final c = center / scale;
    final (reachL, reachR) = _reach(layout);
    final wideRight = w - c.dx - reachR >= c.dx - reachL;
    final low = (spec.seed >> 4).isEven;
    for (final k in const [1.0, 0.85, 0.7]) {
      final r = propRadius * k;
      for (final onRight in [wideRight, !wideRight]) {
        for (final y in [low ? h - r - 4 : r + 4, low ? r + 4 : h - r - 4, h / 2]) {
          final at = Offset(onRight ? w - r - 4 : r + 4, y);
          if (_clearance(at - c, layout) >= r) return (at: at, k: k, onRight: onRight);
        }
      }
    }
    return null;
  }

  /// A glass from above, with what the drink is made of beside it.
  void _glass(Brush b) {
    final canvas = b.canvas;
    final mug = spec.variant == CoverVariant.mug;
    final body = b.compact ? 80.0 : 82.0;
    final outer = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: body));
    Path? handle;
    if (mug) {
      handle = Path()
        ..addOval(const Rect.fromLTRB(58, -30, 108, 30))
        ..addOval(const Rect.fromLTRB(68, -18, 94, 18))
        ..fillType = PathFillType.evenOdd;
    }
    canvas.drawPath(
      outer.shift(const Offset(7, 10)),
      Paint()
        ..color = const Color(0x4D301606)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
    final c = ceramic(brightness);
    if (handle != null) b.solid(handle, c, lift: 5, light: 0.4);
    if (mug) {
      b.solid(outer, c, lift: 0, edge: false, light: 0.45, shade: 0.14);
      b.fill(b.circlePath(body * 0.86), darken(c, 0.2));
      b.mugCake(spec, body);
      return;
    }
    // Glass wall: thin rings of light.
    b.fill(outer, const Color(0x66FFFFFF));
    b.line(outer, const Color(0xCCFFFFFF), 3);
    final drink = spec.base;
    final surface = body * 0.86;
    b.liquid(surface, drink);
    b.line(b.circlePath(surface), alpha(darken(drink, 0.25), 0.6), 2);
    // Froth and swirls.
    for (final p in b.scatter(b.count(46, 8), surface * 0.9)) {
      final ring = (p.distance / surface);
      if (ring > 0.6) b.dot(p, b.rnd.range(2, 5.5), alpha(lighten(drink, 0.6), 0.65));
    }
    final swirl = Path()..addArc(Rect.fromCircle(center: const Offset(6, 4), radius: surface * 0.5), 1.2, 3.4);
    b.line(swirl, alpha(lighten(drink, 0.55), 0.8), 7);
    final ids = {for (final p in spec.pieces) p.id};
    if (ids.contains('frozen_berries')) {
      b.berry(const Offset(-24, -18), b.count(16, 19).toDouble(), const Color(0xFF8B2350), food: 'frozen_berries');
      b.berry(const Offset(2, -30), b.count(13, 16).toDouble(), const Color(0xFF47356B), food: 'frozen_berries');
      b.berry(const Offset(-2, -4), b.count(12, 14).toDouble(), const Color(0xFFB5283C), food: 'frozen_berries');
    } else if (ids.contains('banana')) {
      b.slice(const Offset(-24, -18), 22, const Color(0xFFF5E2A2), const Color(0xFFE3C572), 'banana');
      b.slice(const Offset(4, -30), 18, const Color(0xFFF5E2A2), const Color(0xFFE3C572), 'banana');
    }
    // The straw.
    final straw = Path()
      ..moveTo(16, 14)
      ..lineTo(76, -74);
    b.line(straw.shift(const Offset(6, 9)), const Color(0x44301606), 12);
    b.line(straw, const Color(0xFFF7F1E4), 12);
    for (var i = 1; i < 6; i++) {
      final from = Offset.lerp(const Offset(16, 14), const Offset(76, -74), i / 6)!;
      b.line(Path()..moveTo(from.dx - 4.6, from.dy - 3.2)..lineTo(from.dx + 4.6, from.dy + 3.2), const Color(0xFFC9472F), 5);
    }
    b.dot(const Offset(76, -74), 5, const Color(0xFFDCD4C4));
    // Glass highlights.
    final rect = Rect.fromCircle(center: Offset.zero, radius: body - 5);
    b.line(Path()..addArc(rect, math.pi * 1.02, math.pi * 0.42), const Color(0xE6FFFFFF), 5);
    b.line(Path()..addArc(rect, math.pi * 0.08, math.pi * 0.3), const Color(0x99FFFFFF), 3);
  }

  /// The inside of a deep vessel: nothing of the food goes over its walls.
  RRect? _well(VesselLayout layout) {
    RRect round(double radius) =>
        RRect.fromRectAndRadius(Rect.fromCircle(center: Offset.zero, radius: radius), Radius.circular(radius));
    return switch (spec.vessel) {
      CoverVessel.bowl || CoverVessel.pot => round(layout.radius + 3),
      CoverVessel.pan => round(85),
      CoverVessel.bakingDish => RRect.fromLTRBR(
          -layout.food.width - 2, -layout.food.height - 2, layout.food.width + 2, layout.food.height + 2,
          const Radius.circular(20)),
      _ => null,
    };
  }

  void _food(Brush b, VesselLayout layout) {
    // Round compositions fit the shorter side of a long vessel.
    final r = math.min(layout.food.width, layout.food.height);
    final area = layout.food;
    final well = _well(layout);
    if (well != null) b.canvas.clipRRect(well);
    // Round compositions on a wooden board or in a dish get their own base.
    switch (spec.archetype) {
      case DishArchetype.clearSoup:
        b.clearSoup(spec, r);
      case DishArchetype.creamSoup:
        b.creamSoup(spec, r);
      case DishArchetype.porridge:
        b.porridge(spec, r);
      case DishArchetype.dip:
        if (spec.pieces.any((p) => p.id == 'zucchini' || p.id == 'eggplant')) {
          b.vegetableSpread(spec, r);
        } else {
          b.dip(spec, r);
        }
      case DishArchetype.stew:
        b.stew(spec, r);
      case DishArchetype.choppedSalad:
        if (spec.variant == CoverVariant.julienne) {
          b.julienne(spec, r);
        } else if (spec.pieces.firstOrNull?.id == 'cabbage') {
          b.shreddedSalad(spec, r);
        } else {
          b.choppedSalad(spec, r);
        }
      case DishArchetype.leafSalad:
        b.leafSalad(spec, r);
      case DishArchetype.layeredSalad:
        b.layeredSalad(spec, r);
      case DishArchetype.omelette:
        b.omelette(spec, r);
      case DishArchetype.friedEggs:
        b.friedEggs(spec, r);
      case DishArchetype.boiledEggs:
        b.boiledEggs(spec, r);
      case DishArchetype.thinPancakes:
        b.thinPancakes(spec, r);
      case DishArchetype.thickPancakes:
        b.thickPancakes(spec, r);
      case DishArchetype.cutlets:
        b.cutlets(spec, r);
      case DishArchetype.meatWithSide:
        b.meatWithSide(spec, r);
      case DishArchetype.pasta:
        b.pasta(spec, r);
      case DishArchetype.noodles:
        b.noodles(spec, r);
      case DishArchetype.grains:
        b.grains(spec, r);
      case DishArchetype.potatoes:
        b.potatoes(spec, area);
      case DishArchetype.vegetables:
        spec.variant == CoverVariant.julienne ? b.julienne(spec, r) : b.vegetables(spec, area);
      case DishArchetype.dumplings:
        b.dumplings(spec, r);
      case DishArchetype.stuffed:
        b.stuffed(spec, area);
      case DishArchetype.burger:
        b.burger(spec, area);
      case DishArchetype.sandwiches:
        b.sandwiches(spec, area);
      case DishArchetype.rolls:
        b.rolls(spec, area);
      case DishArchetype.pie:
        b.pie(spec, area);
      case DishArchetype.loaf:
        spec.variant == CoverVariant.brownie ? b.brownie(spec, area) : b.loaf(spec, area);
      case DishArchetype.cookies:
        b.cookies(spec, area);
      case DishArchetype.buns:
        b.buns(spec, area);
      case DishArchetype.casserole:
        b.casserole(spec, area);
      case DishArchetype.dessert:
        b.dessert(spec, r, area);
      case DishArchetype.drink:
        break;
    }
  }

  @override
  bool shouldRepaint(CoverPainter oldDelegate) =>
      oldDelegate.spec != spec || oldDelegate.brightness != brightness || oldDelegate.compact != compact;
}
