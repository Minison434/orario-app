import 'package:flutter/material.dart';

import '../l10n/s_common.dart';
import '../theme/tokens.dart';

enum DayNode { empty, filled, now }

/// One stop of the day: a meal.
@immutable
class DayRailItem {
  const DayRailItem({this.node = DayNode.empty, required this.child, this.label});

  final DayNode node;
  final Widget child;

  /// For example "Сніданок".
  final String? label;
}

/// The day as a route: a vertical line with a node for every meal.
class DayRail extends StatelessWidget {
  const DayRail({super.key, required this.items});

  final List<DayRailItem> items;

  static const _railWidth = 24.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final label = theme.textTheme.labelMedium!;
    final labelLine =
        MediaQuery.textScalerOf(context).scale(label.fontSize!) * (label.height ?? 1.3);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < items.length; i++)
          Stack(
            children: [
              // Positioned takes the height of the content, no IntrinsicHeight.
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: _railWidth,
                child: CustomPaint(
                  painter: _RailPainter(
                    node: items[i].node,
                    // The node sits at the middle of the label line.
                    centerY: items[i].label != null ? labelLine / 2 : Gap.x2,
                    first: i == 0,
                    last: i == items.length - 1,
                    line: scheme.outlineVariant,
                    ring: scheme.outline,
                    fill: scheme.primary,
                    halo: scheme.primaryContainer,
                    surface: scheme.surface,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(
                  left: _railWidth + Gap.md,
                  bottom: i == items.length - 1 ? 0 : Gap.lg,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (items[i].label != null) ...[
                      Text(
                        items[i].label!,
                        semanticsLabel: items[i].node == DayNode.now
                            ? '${items[i].label}, ${SCommon.now}'
                            : null,
                        style: label.copyWith(
                          color: items[i].node == DayNode.now
                              ? scheme.primary
                              : scheme.onSurfaceVariant,
                          fontWeight: items[i].node == DayNode.now ? FontWeight.w800 : null,
                        ),
                      ),
                      const SizedBox(height: Gap.sm),
                    ],
                    items[i].child,
                  ],
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _RailPainter extends CustomPainter {
  const _RailPainter({
    required this.node,
    required this.centerY,
    required this.first,
    required this.last,
    required this.line,
    required this.ring,
    required this.fill,
    required this.halo,
    required this.surface,
  });

  final DayNode node;
  final double centerY;
  final bool first;
  final bool last;
  final Color line;
  final Color ring;
  final Color fill;
  final Color halo;
  final Color surface;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, centerY);
    final top = first ? centerY : 0.0;
    final bottom = last ? centerY : size.height;
    canvas.drawLine(
      Offset(center.dx, top),
      Offset(center.dx, bottom),
      Paint()
        ..color = line
        ..strokeWidth = 2,
    );
    switch (node) {
      case DayNode.empty:
        canvas
          ..drawCircle(center, 6, Paint()..color = surface)
          ..drawCircle(
            center,
            6,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = ring,
          );
      case DayNode.filled:
        canvas.drawCircle(center, 7, Paint()..color = fill);
      case DayNode.now:
        canvas
          ..drawCircle(center, 12, Paint()..color = halo)
          ..drawCircle(center, 8, Paint()..color = fill)
          ..drawCircle(center, 3, Paint()..color = surface);
    }
  }

  @override
  bool shouldRepaint(_RailPainter old) =>
      old.node != node ||
      old.centerY != centerY ||
      old.first != first ||
      old.last != last ||
      old.fill != fill ||
      old.line != line ||
      old.surface != surface;
}
