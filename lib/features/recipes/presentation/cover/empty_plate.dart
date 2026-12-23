import 'package:flutter/material.dart';

import 'cover_spec.dart';
import 'paint_kit.dart';
import 'prop_painters.dart';
import 'vessel_painters.dart';

/// An empty plate with a fork and a spoon, for empty states. Decoration only:
/// the text next to it says what is empty.
class EmptyPlate extends StatelessWidget {
  const EmptyPlate({super.key, this.size = 160});

  /// Height; the width is one and a half times bigger.
  final double size;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: RepaintBoundary(
        child: CustomPaint(
          size: Size(size * 1.5, size),
          painter: EmptyPlatePainter(Theme.of(context).brightness),
        ),
      ),
    );
  }
}

class EmptyPlatePainter extends CustomPainter {
  const EmptyPlatePainter(this.brightness);

  final Brightness brightness;

  static const _spec = CoverSpec(
    seed: 8,
    archetype: DishArchetype.stew,
    variant: CoverVariant.standard,
    vessel: CoverVessel.plate,
    cloth: ClothTone.linen,
    base: Color(0x00000000),
    accent: Color(0x00000000),
    pieces: [],
    garnish: [],
  );

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final scale = size.height / 216;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(scale);
    final brush = Brush(canvas, CoverRandom(_spec.seed), compact: size.height <= 80);
    brush.vessel(_spec, VesselLayout.of(CoverVessel.plate, compact: brush.compact), brightness);
    brush.fork(const Offset(-132, 6), 0.05);
    brush.spoon(const Offset(132, 6), -0.05);
    canvas.restore();
  }

  @override
  bool shouldRepaint(EmptyPlatePainter oldDelegate) => oldDelegate.brightness != brightness;
}
