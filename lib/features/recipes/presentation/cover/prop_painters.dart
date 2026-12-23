import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';

import 'cover_spec.dart';
import 'ingredient_colors.dart';
import 'paint_kit.dart';
import 'piece_painters.dart';

/// Quiet things on the cloth beside the dish, and the cutlery of the empty plate.
extension PropPainters on Brush {
  void _metal(Path p, {double lift = 3}) {
    drop(p, lift);
    final b = p.getBounds();
    canvas.drawPath(
      p,
      Paint()
        ..shader = ui.Gradient.linear(
          b.topLeft,
          b.bottomRight,
          const [Color(0xFFF4F2EE), Color(0xFFBDBAB4), Color(0xFFE2DFD9), Color(0xFF9D9A94)],
          const [0, 0.35, 0.65, 1],
        ),
    );
    line(p, const Color(0x55514A42), 0.8);
  }

  void spoon(Offset at, double angle) {
    final path = Path()
      ..addOval(const Rect.fromLTRB(-14, -68, 14, -28))
      ..addPath(
        Path()
          ..moveTo(-3.5, -30)
          ..quadraticBezierTo(-2.5, 0, -7, 56)
          ..quadraticBezierTo(0, 70, 7, 56)
          ..quadraticBezierTo(2.5, 0, 3.5, -30)
          ..close(),
        Offset.zero,
      );
    _metal(placed(path, at, angle));
    final hollow = Path()..addOval(const Rect.fromLTRB(-8, -61, 8, -36));
    fill(placed(hollow, at, angle), const Color(0x33524A40));
  }

  void fork(Offset at, double angle) {
    final path = Path()
      ..moveTo(-13, -70)
      ..lineTo(-8.5, -70)
      ..lineTo(-7.5, -46)
      ..lineTo(-5.5, -46)
      ..lineTo(-4.3, -70)
      ..lineTo(0, -71)
      ..lineTo(4.3, -70)
      ..lineTo(5.5, -46)
      ..lineTo(7.5, -46)
      ..lineTo(8.5, -70)
      ..lineTo(13, -70)
      ..quadraticBezierTo(15, -34, 4, -28)
      ..quadraticBezierTo(2.5, 0, 7, 56)
      ..quadraticBezierTo(0, 70, -7, 56)
      ..quadraticBezierTo(-2.5, 0, -4, -28)
      ..quadraticBezierTo(-15, -34, -13, -70)
      ..close();
    _metal(placed(path, at, angle));
  }

  void prop(CoverProp p, Offset at, double angle) {
    switch (p) {
      // Shapes without a product of their own record it here.
      case CoverProp.bread || CoverProp.garlic || CoverProp.lemon || CoverProp.tomato:
        ate(p.name);
      default:
        break;
    }
    switch (p) {
      case CoverProp.bread:
        _breadSlice(at, angle);
      case CoverProp.herb:
        final stem = Path()
          ..moveTo(-30, 20)
          ..quadraticBezierTo(-4, 4, 20, -16);
        line(placed(stem, at, angle), const Color(0xFF4F7A34), 3);
        parsleyLeaf(at + polar(angle - 0.7, 18), 19, angle - 0.7);
        parsleyLeaf(at + polar(angle + 1.6, 13), 14, angle + 1.9);
        parsleyLeaf(at + polar(angle + 3.2, 10), 11, angle + 3.6);
      case CoverProp.dill:
        dillSprig(at + const Offset(-6, -8), 27, angle - 0.6);
        dillSprig(at + const Offset(6, 12), 23, angle + 0.3);
      case CoverProp.garlic:
        _garlic(at + const Offset(-8, -4), 19, -0.4);
        _clove(at + const Offset(18, 16), 11, 0.9);
      case CoverProp.lemon:
        _lemonWedge(at, 28, angle);
      case CoverProp.berries:
        const c = Color(0xFF8B2350);
        berry(at + const Offset(-15, 2), 13, c, food: 'frozen_berries');
        berry(at + const Offset(10, -10), 11, const Color(0xFF47356B), food: 'frozen_berries');
        berry(at + const Offset(8, 17), 10, const Color(0xFFB5283C), food: 'frozen_berries');
      case CoverProp.beans:
        const c = Color(0xFF93392E);
        for (var i = 0; i < 6; i++) {
          bean(at + polar(i * 2.39996, 7.0 + i * 4.4), 9, c, rnd.angle(), food: 'beans');
        }
      case CoverProp.tomato:
        final c = ingredientLooks['tomato']!.color;
        solid(blob(at, 24, wobble: 0.03, n: 12), c, lift: 4, light: 0.2, shade: 0.28);
        gloss(at + const Offset(-8, -10), 7, 4.5, 0.5);
        for (var i = 0; i < 5; i++) {
          final a = i * 2 * math.pi / 5 + angle;
          solid(blob(at + polar(a, 6), 8, ry: 2.4, angle: a, n: 6), const Color(0xFF527C32), lift: 0.8, edge: false);
        }
      case CoverProp.mushroom:
        mushroom(at + const Offset(-10, 0), 23, -0.5);
        mushroom(at + const Offset(19, 17), 14, 0.8);
    }
  }

  void _breadSlice(Offset at, double angle) {
    const s = 24.0;
    final path = Path()
      ..moveTo(-s, -s * 0.45)
      ..cubicTo(-s * 1.14, -s * 1.12, -s * 0.3, -s * 1.02, 0, -s * 0.94)
      ..cubicTo(s * 0.3, -s * 1.02, s * 1.14, -s * 1.12, s, -s * 0.45)
      ..lineTo(s * 0.92, s)
      ..lineTo(-s * 0.92, s)
      ..close();
    final shape = placed(path, at, angle);
    solid(shape, const Color(0xFFF4DDA8), lift: 4, edge: false, light: 0.3);
    line(shape, const Color(0xFFA8661F), 5);
    for (final p in scatter(9, s * 0.65, center: at)) {
      oval(p, rnd.range(1.6, 3.4), rnd.range(1.2, 2.4), const Color(0x66B98A45), rnd.angle());
    }
  }

  void _garlic(Offset at, double r, double angle) {
    final path = Path()
      ..moveTo(0, -r * 1.35)
      ..quadraticBezierTo(r * 0.2, -r * 0.8, r, -r * 0.3)
      ..cubicTo(r * 1.35, r * 0.75, r * 0.4, r, 0, r * 0.9)
      ..cubicTo(-r * 0.4, r, -r * 1.35, r * 0.75, -r, -r * 0.3)
      ..quadraticBezierTo(-r * 0.2, -r * 0.8, 0, -r * 1.35)
      ..close();
    solid(placed(path, at, angle), const Color(0xFFF1E8D6), lift: 3.5, light: 0.4);
    for (final k in const [-0.55, 0.0, 0.55]) {
      final rib = Path()
        ..moveTo(0, -r)
        ..quadraticBezierTo(k * r * 1.6, 0, k * r * 0.4, r * 0.85);
      line(placed(rib, at, angle), const Color(0x558A6A78), 1.1);
    }
  }

  void _clove(Offset at, double r, double angle) {
    final path = Path()
      ..moveTo(0, -r * 1.3)
      ..cubicTo(r, -r * 0.4, r * 0.9, r, 0, r)
      ..cubicTo(-r * 0.6, r, -r * 0.6, -r * 0.3, 0, -r * 1.3)
      ..close();
    solid(placed(path, at, angle), const Color(0xFFEEE0D0), lift: 2.5, light: 0.4);
  }

  void _lemonWedge(Offset at, double r, double angle) {
    Path half(double k) => Path()
      ..moveTo(-r * k, 0)
      ..arcToPoint(Offset(r * k, 0), radius: Radius.circular(r * k), clockwise: false)
      ..close();
    solid(placed(half(1), at, angle), const Color(0xFFE9BC22), lift: 3.5, light: 0.3);
    fill(placed(half(0.86), at, angle), const Color(0xFFFBF0BC));
    fill(placed(half(0.74), at, angle), const Color(0xFFF4D648));
    for (var i = 1; i < 5; i++) {
      final a = math.pi * i / 5;
      line(placed(Path()..moveTo(0, 0)..lineTo(math.cos(a) * r * 0.76, math.sin(a) * r * 0.76), at, angle),
          const Color(0xFFFBF0BC), 1.6);
    }
  }
}
