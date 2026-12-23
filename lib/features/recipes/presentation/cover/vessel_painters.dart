import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import 'cover_spec.dart';
import 'paint_kit.dart';

/// Size of a vessel in units (the radius of a round one is 100).
class VesselLayout {
  const VesselLayout({required this.halfW, required this.halfH, required this.food});

  /// Half extents of the whole vessel with handles.
  final double halfW;
  final double halfH;

  /// Half extents of the place for food; equal for round vessels.
  final Size food;

  double get radius => food.width;

  static VesselLayout of(CoverVessel v, {required bool compact}) => switch (v) {
        CoverVessel.bowl => const VesselLayout(halfW: 100, halfH: 100, food: Size(80, 80)),
        CoverVessel.plate => const VesselLayout(halfW: 100, halfH: 100, food: Size(75, 75)),
        CoverVessel.pan => compact
            ? const VesselLayout(halfW: 106, halfH: 106, food: Size(82, 82))
            : const VesselLayout(halfW: 126, halfH: 100, food: Size(84, 84)),
        CoverVessel.pot => compact
            ? const VesselLayout(halfW: 108, halfH: 100, food: Size(77, 77))
            : const VesselLayout(halfW: 118, halfH: 100, food: Size(78, 78)),
        CoverVessel.board => compact
            ? const VesselLayout(halfW: 100, halfH: 94, food: Size(88, 82))
            : const VesselLayout(halfW: 134, halfH: 100, food: Size(108, 84)),
        CoverVessel.bakingDish => compact
            ? const VesselLayout(halfW: 102, halfH: 90, food: Size(84, 72))
            : const VesselLayout(halfW: 130, halfH: 96, food: Size(106, 76)),
        CoverVessel.glass => const VesselLayout(halfW: 90, halfH: 90, food: Size(68, 68)),
      };
}

/// Warm ceramic; a little dimmer in the dark theme so that it does not glow.
Color ceramic(Brightness b) => b == Brightness.dark ? const Color(0xFFD8D0C2) : const Color(0xFFF7F2E8);

const _rims = [null, Color(0xFF3F6277), Color(0xFFB4603F), null, Color(0xFF64794A)];

Color clothColor(ClothTone tone, Brightness b) {
  final (double h, double s, double l) = switch (tone) {
    ClothTone.ochre => (36.0, 0.50, 0.70),
    ClothTone.cream => (43.0, 0.52, 0.82),
    ClothTone.green => (92.0, 0.21, 0.68),
    ClothTone.linen => (34.0, 0.24, 0.72),
    ClothTone.rose => (9.0, 0.40, 0.78),
    ClothTone.slate => (208.0, 0.19, 0.69),
  };
  if (b == Brightness.dark) return HSLColor.fromAHSL(1, h, s * 0.6, 0.19).toColor();
  return HSLColor.fromAHSL(1, h, s, l).toColor();
}

/// The tablecloth, drawn in pixels: one flat tone. [light] adds a very soft
/// falloff from the upper left.
void paintCloth(Canvas canvas, Size size, CoverSpec spec, Brightness brightness, {required bool light}) {
  final rect = Offset.zero & size;
  canvas.drawRect(rect, Paint()..color = clothColor(spec.cloth, brightness));
  if (!light) return;
  canvas.drawRect(
    rect,
    Paint()
      ..shader = ui.Gradient.linear(
        Offset.zero,
        Offset(size.width, size.height),
        const [Color(0x12FFF4DC), Color(0x00000000), Color(0x12341805)],
        const [0, 0.5, 1],
      ),
  );
}

extension VesselPainters on Brush {
  /// The single soft shadow of the cover.
  void _softShadow(Path p, double lift) {
    canvas.drawPath(
      p.shift(Offset(lift * 0.7, lift)),
      Paint()
        ..color = const Color(0x55301606)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6),
    );
  }

  void _surface(Path p, Color c, {double light = 0.5, double shade = 0.12}) {
    final b = p.getBounds();
    canvas.drawPath(
      p,
      Paint()
        ..shader = ui.Gradient.linear(b.topLeft, b.bottomRight, [lighten(c, light), c, darken(c, shade)], const [0, 0.45, 1]),
    );
  }

  Path _circle(double r, [Offset c = Offset.zero]) => Path()..addOval(Rect.fromCircle(center: c, radius: r));

  /// Highlight arc on the upper left of a rim and shade on the lower right.
  void _rimLight(double r, double width) {
    final rect = Rect.fromCircle(center: Offset.zero, radius: r);
    line(Path()..addArc(rect, math.pi * 0.98, math.pi * 0.54), const Color(0xD9FFFFFF), width);
    line(Path()..addArc(rect, math.pi * 0.02, math.pi * 0.46), const Color(0x2E3B1D0C), width * 1.3);
  }

  /// Inner wall of a deep vessel: in shadow at the upper left, lit at the lower right.
  void _wall(double r, Color c) {
    canvas.drawPath(
      _circle(r),
      Paint()
        ..shader = ui.Gradient.linear(
          Offset(-r * 0.75, -r * 0.75),
          Offset(r * 0.75, r * 0.75),
          [darken(c, 0.3), darken(c, 0.1), lighten(c, 0.5)],
          const [0, 0.5, 1],
        ),
    );
    line(_circle(r), alpha(darken(c, 0.35), 0.45), 1);
  }

  Color? _rimColor(int seed) => _rims[(seed >> 3) % _rims.length];

  /// Draws the empty vessel; food goes on top of it.
  void vessel(CoverSpec spec, VesselLayout layout, Brightness brightness) {
    final c = ceramic(brightness);
    final rim = _rimColor(spec.seed);
    switch (spec.vessel) {
      case CoverVessel.bowl:
        _softShadow(_circle(100), 9);
        _surface(_circle(100), c);
        if (rim != null) {
          line(_circle(93.5), alpha(rim, 0.9), 4.2);
        }
        _rimLight(97, 2.6);
        _wall(layout.radius + 6, c);
      case CoverVessel.plate:
        _softShadow(_circle(100), 6);
        _surface(_circle(100), c);
        _rimLight(97, 2.4);
        if (rim != null) {
          line(_circle(91), alpha(rim, 0.85), 2.6);
          line(_circle(86), alpha(rim, 0.55), 0.9);
        }
        // The well of the plate.
        canvas.drawPath(
          _circle(76),
          Paint()
            ..shader = ui.Gradient.linear(
              const Offset(-56, -56),
              const Offset(56, 56),
              [darken(c, 0.1), c, lighten(c, 0.5)],
              const [0, 0.5, 1],
            ),
        );
        line(_circle(76), alpha(darken(c, 0.3), 0.3), 0.9);
      case CoverVessel.pan:
        _pan(layout, brightness);
      case CoverVessel.pot:
        _pot(spec.seed, layout, c);
      case CoverVessel.board:
        _board(layout, brightness);
      case CoverVessel.bakingDish:
        _bakingDish(spec.seed, layout, c);
      case CoverVessel.glass:
        break;
    }
  }

  void _pan(VesselLayout layout, Brightness brightness) {
    const iron = Color(0xFF3E3A37);
    // The handle points to the right, upwards on a thumbnail.
    final angle = compact ? -math.pi / 4 : -0.12;
    final length = compact ? 136.0 : 160.0;
    final handle = placed(Path()..addRRect(RRect.fromLTRBR(80, -10, length, 10, const Radius.circular(9))), Offset.zero, angle);
    final pan = _circle(96)..addPath(handle, Offset.zero);
    _softShadow(pan, 8);
    _surface(handle, const Color(0xFF4A4440), light: 0.2);
    line(placed(Path()..moveTo(108, -4)..lineTo(length - 16, -4), Offset.zero, angle), const Color(0x44FFFFFF), 2.4);
    if (!compact) dot(polar(angle, length - 10), 3.4, const Color(0xFF221F1D));
    _surface(_circle(96), iron, light: 0.22, shade: 0.4);
    _rimLight(93, 2);
    canvas.drawPath(
      _circle(86),
      Paint()
        ..shader = ui.Gradient.radial(
          const Offset(18, 22),
          110,
          const [Color(0xFF3B3633), Color(0xFF2B2725), Color(0xFF1B1817)],
          const [0, 0.65, 1],
        ),
    );
    line(Path()..addArc(const Rect.fromLTRB(-72, -72, 72, 72), 0.2, 1.1), const Color(0x22FFFFFF), 3);
  }

  void _pot(int seed, VesselLayout layout, Color c) {
    const enamels = [Color(0xFFA4402F), Color(0xFF35566B), Color(0xFF4F6B4A), Color(0xFF9A5A2C)];
    final enamel = enamels[(seed >> 5) % enamels.length];
    final handles = Path()
      ..addRRect(RRect.fromLTRBR(-layout.halfW, -24, -82, 24, const Radius.circular(13)))
      ..addRRect(RRect.fromLTRBR(82, -24, layout.halfW, 24, const Radius.circular(13)));
    _softShadow(_circle(96)..addPath(handles, Offset.zero), 10);
    _surface(handles, darken(enamel, 0.1), light: 0.25, shade: 0.25);
    _surface(_circle(96), enamel, light: 0.3, shade: 0.25);
    _rimLight(92, 2.4);
    _surface(_circle(87), c, light: 0.4);
    _wall(layout.radius + 5, c);
  }

  void _board(VesselLayout layout, Brightness brightness) {
    final wood = brightness == Brightness.dark ? const Color(0xFFA67A4C) : const Color(0xFFC39261);
    final w = layout.halfW - 2, h = layout.halfH - 8;
    final board = Path()..addRRect(RRect.fromLTRBR(-w, -h, w, h, const Radius.circular(20)));
    _softShadow(board, 8);
    // The side of the board shows its thickness.
    fill(board.shift(const Offset(2, 5)), darken(wood, 0.35));
    _surface(board, wood, light: 0.2, shade: 0.12);
    canvas.save();
    canvas.clipPath(board);
    for (var i = 0; i < (compact ? 3 : 11); i++) {
      final y = -h + (i + rnd.range(0.2, 0.8)) * 2 * h / (compact ? 3 : 11);
      final grain = Path()
        ..moveTo(-w, y)
        ..cubicTo(-w * 0.35, y + rnd.range(-9, 9), w * 0.3, y + rnd.range(-9, 9), w, y + rnd.range(-6, 6));
      line(grain, alpha(darken(wood, 0.3), rnd.range(0.14, 0.3)), rnd.range(0.8, 2.6));
    }
    canvas.restore();
    line(
      Path()
        ..moveTo(-w + 3, h - 22)
        ..lineTo(-w + 3, -h + 20)
        ..quadraticBezierTo(-w + 3, -h + 3, -w + 20, -h + 3)
        ..lineTo(w - 22, -h + 3),
      alpha(lighten(wood, 0.6), 0.7),
      2,
    );
    if (!compact) {
      final hole = Offset(w - 13, 0);
      oval(hole, 5.5, 15, darken(wood, 0.5));
      oval(hole + const Offset(1, 1.6), 4.2, 13, const Color(0x55000000));
    }
  }

  void _bakingDish(int seed, VesselLayout layout, Color c) {
    const glazes = [Color(0xFFB65A3A), Color(0xFFF1EBDD), Color(0xFF476A80), Color(0xFF6E8456)];
    var glaze = glazes[(seed >> 4) % glazes.length];
    if (glaze == const Color(0xFFF1EBDD)) glaze = c;
    final w = layout.halfW, h = layout.halfH;
    final inner = layout.food;
    final body = Path()..addRRect(RRect.fromLTRBR(-w + 10, -h, w - 10, h, const Radius.circular(30)));
    final ears = Path()
      ..addRRect(RRect.fromLTRBR(-w, -h * 0.42, -w + 24, h * 0.42, const Radius.circular(12)))
      ..addRRect(RRect.fromLTRBR(w - 24, -h * 0.42, w, h * 0.42, const Radius.circular(12)));
    _softShadow(Path.from(body)..addPath(ears, Offset.zero), 9);
    _surface(ears, glaze, light: 0.3, shade: 0.2);
    _surface(body, glaze, light: 0.3, shade: 0.2);
    line(
      Path()
        ..moveTo(-w + 14, h * 0.4)
        ..lineTo(-w + 14, -h + 30)
        ..quadraticBezierTo(-w + 14, -h + 4, -w + 40, -h + 4)
        ..lineTo(w * 0.3, -h + 4),
      const Color(0xBBFFFFFF),
      2.6,
    );
    final well = Path()
      ..addRRect(RRect.fromLTRBR(-inner.width - 4, -inner.height - 4, inner.width + 4, inner.height + 4, const Radius.circular(22)));
    final b = well.getBounds();
    canvas.drawPath(
      well,
      Paint()
        ..shader = ui.Gradient.linear(b.topLeft, b.bottomRight, [darken(c, 0.3), darken(c, 0.06), lighten(c, 0.5)], const [0, 0.5, 1]),
    );
  }
}
