import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../domain/portion_geometry.dart';
import '../domain/portion_profile.dart';

/// Draws a plate or bowl with the food of [group], seen from above, in real
/// sizes: everything below is in centimeters. A dinner plate is 26 cm, a soup
/// bowl 22 cm. The amount of food comes from the percent:
/// - mounds (potato, pasta, salad) grow with the cube root of the mass;
/// - liquids and porridge fill a spherical bowl, so the surface follows the volume;
/// - a cutlet is always 9.5 x 6 cm (80 g), only their number changes.
/// The picture is stable (fixed random seed per group and step).
class PlatePainter extends CustomPainter {
  const PlatePainter({required this.group, required this.percent, required this.rim});

  final DishGroup group;
  final int percent;

  /// Color of the thin outline of the dish.
  final Color rim;

  static const _plateRadiusCm = 11.0;
  static const _bowlRadiusCm = 10.5;

  bool get _isBowl => group == DishGroup.soup;

  /// Amount of food in g (ml for soup) at the current percent.
  double get _amount => group.standardAmount * percent / 100;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = math.min(size.width, size.height) / 2 - 3;
    _drawDish(canvas, center, r);

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(r / (_isBowl ? _bowlRadiusCm : _plateRadiusCm));
    final rnd = math.Random(group.index * 31 + portionLevelForPercent(percent) * 7 + 5);
    switch (group) {
      case DishGroup.potatoCutlet:
        _potatoCutlet(canvas, rnd);
      case DishGroup.soup:
        _soup(canvas, rnd);
      case DishGroup.pasta:
        _pasta(canvas, rnd);
      case DishGroup.porridge:
        _porridge(canvas, rnd);
      case DishGroup.salad:
        _salad(canvas, rnd);
    }
    canvas.restore();
  }

  // ---- dish (pixels) ------------------------------------------------------

  void _drawDish(Canvas canvas, Offset c, double r) {
    canvas.drawCircle(
      c + Offset(0, r * 0.05),
      r,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.28)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 0.05),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..shader = ui.Gradient.radial(
          c - Offset(r * 0.3, r * 0.3),
          r * 1.4,
          const [Color(0xFFFFFFFF), Color(0xFFE4E4DE)],
        ),
    );
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..color = rim.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );
    if (_isBowl) {
      // Inner wall of the bowl (inner top radius 8.5 of 10.5 cm): darker towards the rim.
      final inner = r * 8.5 / _bowlRadiusCm;
      canvas.drawCircle(
        c,
        inner,
        Paint()
          ..shader = ui.Gradient.radial(
            c + Offset(r * 0.1, r * 0.1),
            inner,
            const [Color(0xFFF7F7F2), Color(0xFFEFEFE9), Color(0xFFBDBDB4)],
            const [0.0, 0.6, 1.0],
          ),
      );
    } else {
      // A 22 cm dinner plate: the flat part is about 17 cm wide.
      final well = r * 8.5 / _plateRadiusCm;
      canvas.drawCircle(
        c,
        well,
        Paint()
          ..shader = ui.Gradient.linear(
            c - Offset(well * 0.8, well * 0.8),
            c + Offset(well * 0.8, well * 0.8),
            const [Color(0xFFE6E6E0), Color(0xFFFFFFFF)],
          ),
      );
      canvas.drawCircle(
        c,
        well,
        Paint()
          ..color = const Color(0xFFBDBDB5).withValues(alpha: 0.5)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1,
      );
    }
  }

  // ---- helpers (centimeters) ----------------------------------------------

  Path _blob(Offset c, double rad, math.Random rnd, {int n = 11, double wobble = 0.06}) {
    final pts = [
      for (var i = 0; i < n; i++)
        c + Offset.fromDirection(2 * math.pi * i / n, rad * (1 + (rnd.nextDouble() - 0.5) * 2 * wobble)),
    ];
    Offset mid(Offset a, Offset b) => Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    final path = Path()..moveTo(mid(pts[n - 1], pts[0]).dx, mid(pts[n - 1], pts[0]).dy);
    for (var i = 0; i < n; i++) {
      final m = mid(pts[i], pts[(i + 1) % n]);
      path.quadraticBezierTo(pts[i].dx, pts[i].dy, m.dx, m.dy);
    }
    return path..close();
  }

  void _shadow(Canvas canvas, Path p, {double dy = 0.4, double blur = 0.4, double alpha = 0.35}) {
    canvas.save();
    canvas.translate(0, dy);
    canvas.drawPath(
      p,
      Paint()
        ..color = Colors.black.withValues(alpha: alpha)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, blur),
    );
    canvas.restore();
  }

  void _fillRadial(Canvas canvas, Path p, Rect box, Color light, Color dark) {
    canvas.drawPath(
      p,
      Paint()
        ..shader = ui.Gradient.radial(
          box.center + Offset(box.width * -0.25, box.height * -0.3),
          box.longestSide * 0.8,
          [light, dark],
        ),
    );
  }

  void _speckles(Canvas canvas, Path clip, Rect box, math.Random rnd, int count, List<Color> colors, double minR, double maxR) {
    canvas.save();
    canvas.clipPath(clip);
    for (var i = 0; i < count; i++) {
      final p = Offset(box.left + rnd.nextDouble() * box.width, box.top + rnd.nextDouble() * box.height);
      canvas.drawCircle(
        p,
        minR + rnd.nextDouble() * (maxR - minR),
        Paint()..color = colors[rnd.nextInt(colors.length)].withValues(alpha: 0.35 + rnd.nextDouble() * 0.45),
      );
    }
    canvas.restore();
  }

  Path _oval(Offset c, double rx, double ry, double angle) {
    final m = Matrix4.translationValues(c.dx, c.dy, 0)..rotateZ(angle);
    // Path.transform returns a new path, so it must not be used in a cascade.
    final base = Path()..addOval(Rect.fromCenter(center: Offset.zero, width: rx * 2, height: ry * 2));
    return base.transform(m.storage);
  }

  Offset _inCircle(math.Random rnd, double maxR) =>
      Offset.fromDirection(rnd.nextDouble() * math.pi * 2, math.sqrt(rnd.nextDouble()) * maxR);

  /// Points spread evenly inside a circle (golden angle), so slices do not clump.
  Offset _spiral(int i, int count, double maxR, double phase) =>
      Offset.fromDirection(i * 2.399963 + phase, maxR * math.sqrt((i + 0.5) / count));

  // ---- foods ---------------------------------------------------------------

  void _potatoCutlet(Canvas canvas, math.Random rnd) {
    final total = _amount.round();
    final count = cutletCount(total);
    final d = moundDiameterCm(9, 150, mashGrams(total).toDouble());

    // Mashed potato mound: left edge stays at the same place, it grows to the right.
    final cx = -8.6 + d / 2;
    final mash = _blob(Offset(cx, 0), d / 2, rnd, wobble: 0.05);
    final box = mash.getBounds();
    _shadow(canvas, mash);
    _fillRadial(canvas, mash, box, const Color(0xFFFCF1C9), const Color(0xFFE6C97C));
    _speckles(canvas, mash, box, rnd, (d * d * 1.2).round(), const [Color(0xFFFFFFFF), Color(0xFFD9B968)], 0.06, 0.16);
    canvas.save();
    canvas.clipPath(mash);
    final fork = Paint()
      ..color = const Color(0xFFC8A95B).withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.14;
    for (var i = -9; i <= 9; i++) {
      final x = cx + i * 0.7;
      canvas.drawLine(Offset(x - 0.2, -d / 2), Offset(x + 0.2, d / 2), fork);
    }
    canvas.restore();
    final butter = Path()
      ..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: Offset(cx - 0.4, -0.4), width: 1.7, height: 1.2), const Radius.circular(0.25)));
    _shadow(canvas, butter, dy: 0.15, blur: 0.15, alpha: 0.25);
    _fillRadial(canvas, butter, butter.getBounds(), const Color(0xFFFFF4A8), const Color(0xFFF0C94E));
    final dill = Paint()
      ..color = const Color(0xFF3F8F3A)
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 0.13;
    for (var i = 0; i < 10; i++) {
      final p = Offset(cx + 0.6, 1.0) + _inCircle(rnd, d * 0.2);
      canvas.drawLine(p, p + Offset.fromDirection(rnd.nextDouble() * math.pi * 2, 0.55), dill);
    }

    // Cutlets: always the same size, stacked in a column to the right of the mound.
    final spacing = switch (count) { 1 => 0.0, 2 => 6.0, 3 => 5.0, _ => 3.9 };
    final x = math.min(cx + d / 2 + 0.8 + cutletLengthCm / 2, 5.2); // big portions overlap the mound
    for (var i = 0; i < count; i++) {
      final y = (i - (count - 1) / 2) * spacing;
      final angle = (rnd.nextDouble() - 0.5) * 0.25;
      final cutlet = _oval(Offset(x + (rnd.nextDouble() - 0.5) * 0.5, y), cutletLengthCm / 2, cutletWidthCm / 2, angle);
      final b = cutlet.getBounds();
      _shadow(canvas, cutlet, dy: 0.45, blur: 0.4);
      _fillRadial(canvas, cutlet, b, const Color(0xFFC98A52), const Color(0xFF74401F));
      _speckles(canvas, cutlet, b, rnd, 90, const [Color(0xFF4A2812), Color(0xFFD9A066), Color(0xFF5E3319)], 0.08, 0.2);
      canvas.drawPath(
        cutlet,
        Paint()
          ..color = const Color(0xFF4F2A12).withValues(alpha: 0.7)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 0.22,
      );
    }
  }

  void _soup(Canvas canvas, math.Random rnd) {
    final n = percent / 100;
    final a = bowlSurfaceDiameterCm(_amount) / 2;
    final broth = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: a));
    canvas.drawPath(
      broth,
      Paint()
        ..shader = ui.Gradient.radial(Offset(-a * 0.2, -a * 0.25), a * 1.2, const [Color(0xFFF0B84C), Color(0xFFD08423), Color(0xFFA85F14)], const [0.0, 0.7, 1.0]),
    );
    canvas.save();
    canvas.clipPath(broth);
    for (var i = 0; i < (10 * n).round(); i++) {
      final p = _inCircle(rnd, a * 0.85);
      canvas.drawCircle(p, 0.62, Paint()..color = const Color(0xFFD9611A));
      canvas.drawCircle(p, 0.42, Paint()..color = const Color(0xFFF3A04B));
    }
    for (var i = 0; i < (8 * n).round(); i++) {
      final p = _inCircle(rnd, a * 0.82);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(rnd.nextDouble() * math.pi);
      final cube = RRect.fromRectAndRadius(Rect.fromCenter(center: Offset.zero, width: 1.5, height: 1.5), const Radius.circular(0.2));
      canvas.drawRRect(cube.shift(const Offset(0.1, 0.15)), Paint()..color = Colors.black.withValues(alpha: 0.18));
      canvas.drawRRect(cube, Paint()..color = const Color(0xFFF2DFA6));
      canvas.drawRRect(cube, Paint()..color = const Color(0xFFCDB071)..style = PaintingStyle.stroke..strokeWidth = 0.1);
      canvas.restore();
    }
    for (var i = 0; i < (30 * n).round(); i++) {
      canvas.drawCircle(_inCircle(rnd, a * 0.93), 0.12 + rnd.nextDouble() * 0.12, Paint()..color = const Color(0xFF3F8F3A));
    }
    for (var i = 0; i < (8 * n).round(); i++) {
      canvas.drawOval(Rect.fromCenter(center: _inCircle(rnd, a * 0.85), width: 0.9, height: 0.55), Paint()..color = Colors.white.withValues(alpha: 0.28));
    }
    canvas.restore();
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: a * 0.86),
      math.pi * 1.05,
      math.pi * 0.35,
      false,
      Paint()..color = Colors.white.withValues(alpha: 0.3)..style = PaintingStyle.stroke..strokeCap = StrokeCap.round..strokeWidth = 0.3,
    );
    canvas.drawCircle(Offset.zero, a, Paint()..color = const Color(0xFF7A430C).withValues(alpha: 0.5)..style = PaintingStyle.stroke..strokeWidth = 0.25);
  }

  void _pasta(Canvas canvas, math.Random rnd) {
    // Spaghetti: smooth strands (0.3 cm wide, about 15 cm long) wound into a nest,
    // topped with bolognese sauce, parmesan and basil. 200 g cooked is about 11 cm wide.
    final n = percent / 100;
    final a = moundDiameterCm(11, 200, _amount) / 2;
    final nest = Path()..addOval(Rect.fromCircle(center: Offset.zero, radius: a));
    _shadow(canvas, nest, dy: 0.5, blur: 0.5, alpha: 0.3);
    canvas.save();
    canvas.clipPath(nest);
    const colors = [Color(0xFFEBCB6E), Color(0xFFF2D983), Color(0xFFE6C25E), Color(0xFFF6E19A)];
    final strands = (math.pi * 2 * a / (0.3 * 2.9)).round();
    for (var i = 0; i < strands; i++) {
      final rho = a * (0.12 + 0.88 * math.sqrt(rnd.nextDouble()));
      final start = rnd.nextDouble() * math.pi * 2;
      final sweep = math.pi * (1.1 + rnd.nextDouble() * 1.3);
      final wobble = 0.1 + rnd.nextDouble() * 0.25;
      final phase = rnd.nextDouble() * math.pi * 2;
      final drift = (rnd.nextDouble() - 0.5) * 0.6; // the loop slowly changes radius
      // Every strand is a slightly squashed loop around its own centre, so the nest is loose.
      final squash = Offset(0.88 + rnd.nextDouble() * 0.24, 0.88 + rnd.nextDouble() * 0.24);
      final shift = _inCircle(rnd, a * 0.14);
      final path = Path();
      const steps = 36;
      for (var s = 0; s <= steps; s++) {
        final t = s / steps;
        final ang = start + sweep * t;
        final rad = rho * (1 + drift * t) + wobble * math.sin(ang * 2 + phase) * rho * 0.12;
        final q = Offset.fromDirection(ang, rad);
        final p = Offset(q.dx * squash.dx, q.dy * squash.dy) + shift;
        s == 0 ? path.moveTo(p.dx, p.dy) : path.lineTo(p.dx, p.dy);
      }
      final color = colors[rnd.nextInt(colors.length)];
      canvas.drawPath(path.shift(const Offset(0.06, 0.1)), Paint()..color = Colors.black.withValues(alpha: 0.2)..style = PaintingStyle.stroke..strokeWidth = 0.34..strokeCap = StrokeCap.round);
      canvas.drawPath(path, Paint()..color = color..style = PaintingStyle.stroke..strokeWidth = 0.3..strokeCap = StrokeCap.round);
      canvas.drawPath(path.shift(const Offset(-0.04, -0.05)), Paint()..color = Colors.white.withValues(alpha: 0.35)..style = PaintingStyle.stroke..strokeWidth = 0.08..strokeCap = StrokeCap.round);
    }
    canvas.restore();

    // Bolognese: a mound of mince in red sauce.
    final sr = moundDiameterCm(5.4, 200, _amount) / 2;
    final sauce = _blob(const Offset(0.1, -0.2), sr, rnd, n: 10, wobble: 0.1);
    final box = sauce.getBounds();
    _shadow(canvas, sauce, dy: 0.35, blur: 0.35, alpha: 0.35);
    _fillRadial(canvas, sauce, box, const Color(0xFFC4412F), const Color(0xFF7A1F14));
    canvas.save();
    canvas.clipPath(sauce);
    const bits = [Color(0xFF8A2A1C), Color(0xFF5E170E), Color(0xFFA33423), Color(0xFF6E2417)];
    for (var i = 0; i < (70 * n).round(); i++) {
      final p = box.center + _inCircle(rnd, sr);
      canvas.drawCircle(p, 0.12 + rnd.nextDouble() * 0.18, Paint()..color = bits[rnd.nextInt(bits.length)].withValues(alpha: 0.85));
    }
    for (var i = 0; i < (18 * n).round(); i++) {
      final p = box.center + _inCircle(rnd, sr * 0.9);
      canvas.drawOval(Rect.fromCenter(center: p, width: 0.35, height: 0.2), Paint()..color = const Color(0xFFE9806C).withValues(alpha: 0.7));
    }
    canvas.restore();
    // Parmesan shavings.
    for (var i = 0; i < (6 * n).round().clamp(3, 9); i++) {
      final p = box.center + _inCircle(rnd, sr * 0.7);
      final shard = _oval(p, 0.5, 0.17, rnd.nextDouble() * math.pi);
      canvas.drawPath(shard.shift(const Offset(0.04, 0.07)), Paint()..color = Colors.black.withValues(alpha: 0.2));
      canvas.drawPath(shard, Paint()..color = const Color(0xFFF7E7A8));
    }
    // Basil.
    for (final k in const [0.0, 1.0]) {
      final leaf = _oval(Offset(0.2 + k * 0.55, -0.35 + k * 0.25), 0.85, 0.5, 0.5 + k * 1.4);
      _shadow(canvas, leaf, dy: 0.1, blur: 0.12, alpha: 0.3);
      _fillRadial(canvas, leaf, leaf.getBounds(), const Color(0xFF7DBB5A), const Color(0xFF2F7A30));
      canvas.drawLine(Offset(0.2 + k * 0.55, -0.35 + k * 0.25) - Offset.fromDirection(0.5 + k * 1.4, 0.6), Offset(0.2 + k * 0.55, -0.35 + k * 0.25) + Offset.fromDirection(0.5 + k * 1.4, 0.6),
          Paint()..color = const Color(0xFFD8F0B5).withValues(alpha: 0.6)..strokeWidth = 0.07);
    }
  }

  void _porridge(Canvas canvas, math.Random rnd) {
    // Cooked buckwheat served as a low mound on a plate: 250 g is about 13 cm wide.
    final a = moundDiameterCm(13, 250, _amount) / 2;
    final bed = _blob(Offset.zero, a, rnd, wobble: 0.04);
    _shadow(canvas, bed, dy: 0.5, blur: 0.5, alpha: 0.3);
    canvas.drawPath(bed, Paint()..shader = ui.Gradient.radial(Offset(-a * 0.2, -a * 0.2), a * 1.2, const [Color(0xFF8B5A2B), Color(0xFF5A3517)]));
    canvas.save();
    canvas.clipPath(bed);
    const palette = [Color(0xFF8A5528), Color(0xFF9C6532), Color(0xFFB07A3F), Color(0xFF6E421F), Color(0xFFA06A36)];
    // A grain is about 0.55 x 0.36 cm.
    final grains = (math.pi * a * a / 0.155 * 1.2).round();
    for (var i = 0; i < grains; i++) {
      final p = _inCircle(rnd, a);
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(rnd.nextDouble() * math.pi);
      final grain = Rect.fromCenter(center: Offset.zero, width: 0.55, height: 0.36);
      canvas.drawOval(grain.shift(const Offset(0.05, 0.07)), Paint()..color = Colors.black.withValues(alpha: 0.25));
      canvas.drawOval(grain, Paint()..color = palette[rnd.nextInt(palette.length)]);
      canvas.restore();
    }
    canvas.restore();
    final butter = Path()
      ..addRRect(RRect.fromRectAndRadius(Rect.fromCenter(center: const Offset(0.3, -0.3), width: 2.2, height: 1.5), const Radius.circular(0.3)));
    _shadow(canvas, butter, dy: 0.2, blur: 0.2, alpha: 0.4);
    _fillRadial(canvas, butter, butter.getBounds(), const Color(0xFFFFF4A8), const Color(0xFFEFC14A));
    canvas.drawPath(butter, Paint()..color = const Color(0xFFC79A2B).withValues(alpha: 0.6)..style = PaintingStyle.stroke..strokeWidth = 0.07);
  }

  void _salad(Canvas canvas, math.Random rnd) {
    final n = percent / 100;
    final a = moundDiameterCm(12.5, 200, _amount) / 2;
    // Lettuce leaves (about 8 x 4.5 cm) form the bed.
    final leaves = math.max(3, (6 * n).round());
    for (var i = 0; i < leaves; i++) {
      final ang = i * 2 * math.pi / leaves + rnd.nextDouble() * 0.4;
      final leaf = _oval(Offset.fromDirection(ang, a * 0.45), 4.0, 2.25, ang + 0.5);
      _shadow(canvas, leaf, dy: 0.25, blur: 0.3, alpha: 0.3);
      _fillRadial(canvas, leaf, leaf.getBounds(), Color.lerp(const Color(0xFF8CCB62), const Color(0xFF6DB255), rnd.nextDouble())!, const Color(0xFF357F35));
    }
    // Cucumber slices (3.6 cm), tomato slices (5 cm), red onion rings.
    final cucumbers = math.max(2, (6 * n).round());
    for (var i = 0; i < cucumbers; i++) {
      final c = _spiral(i, cucumbers, a * 0.75, 0.6);
      final slice = Path()..addOval(Rect.fromCircle(center: c, radius: 1.8));
      _shadow(canvas, slice, dy: 0.2, blur: 0.25, alpha: 0.3);
      canvas.drawPath(slice, Paint()..color = const Color(0xFF3F7F34));
      canvas.drawCircle(c, 1.45, Paint()..color = const Color(0xFFCFE8A0));
      for (var s = 0; s < 8; s++) {
        canvas.drawCircle(c + Offset.fromDirection(s * math.pi / 4, 0.8), 0.12, Paint()..color = const Color(0xFFF1F7D2));
      }
    }
    final tomatoes = math.max(2, (5 * n).round());
    for (var i = 0; i < tomatoes; i++) {
      final c = _spiral(i, tomatoes, a * 0.7, 2.4);
      final slice = Path()..addOval(Rect.fromCircle(center: c, radius: 2.5));
      _shadow(canvas, slice, dy: 0.25, blur: 0.3, alpha: 0.35);
      canvas.drawPath(slice, Paint()..color = const Color(0xFFD63A2A));
      canvas.drawCircle(c, 2.0, Paint()..color = const Color(0xFFEE6B55));
      for (var s = 0; s < 6; s++) {
        canvas.drawOval(
          Rect.fromCenter(center: c + Offset.fromDirection(s * math.pi / 3 + 0.3, 1.1), width: 0.6, height: 0.38),
          Paint()..color = const Color(0xFFF7D98B),
        );
      }
    }
    final onions = math.max(1, (2 * n).round());
    for (var i = 0; i < onions; i++) {
      canvas.drawArc(
        Rect.fromCircle(center: _spiral(i, onions, a * 0.5, 4.0), radius: 1.5),
        0.3,
        4.6,
        false,
        Paint()..color = const Color(0xFF9B3E8A)..style = PaintingStyle.stroke..strokeWidth = 0.4..strokeCap = StrokeCap.round,
      );
    }
  }

  @override
  bool shouldRepaint(PlatePainter old) => old.percent != percent || old.group != group || old.rim != rim;
}
