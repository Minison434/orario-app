import 'package:flutter/material.dart';

import '../../domain/recipe.dart';
import 'cover_painter.dart';
import 'cover_spec.dart';

/// The drawn cover of a dish: fills the space it is given.
class DishCover extends StatelessWidget {
  const DishCover({super.key, required this.recipe});

  final Recipe recipe;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        isComplex: true,
        painter: CoverPainter(spec: coverSpecFor(recipe), brightness: Theme.of(context).brightness),
      ),
    );
  }
}
