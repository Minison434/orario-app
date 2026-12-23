import 'package:flutter/material.dart';

import '../l10n/s_common.dart';
import '../money/money.dart';
import '../money/money_format.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';
import '../ui/motion.dart';

enum PriceTagKind {
  normal,

  /// The best offer, labelled "найвигідніше".
  best,

  /// A demo price: an outline only.
  muted,
}

/// The yellow price tag with a cut corner and a hole. Yellow means money.
class PriceTag extends StatelessWidget {
  const PriceTag(this.amount, {super.key, this.kind = PriceTagKind.normal, this.caption})
      : text = null;

  /// A tag with any money text, for example "економія 42 грн".
  const PriceTag.text(String this.text, {super.key, this.kind = PriceTagKind.normal, this.caption})
      : amount = null;

  /// Null (without [text]) shows "ціни немає" in an outline tag.
  final Money? amount;
  final String? text;
  final PriceTagKind kind;

  /// A small line above the value, for example the store.
  final String? caption;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = AppColors.of(context);
    final missing = text == null && amount == null;
    final outline = missing || kind == PriceTagKind.muted;
    final value = text ?? amount?.uah ?? SCommon.noPrice;
    final ink = outline ? theme.colorScheme.onSurfaceVariant : colors.onTag;
    final labels = [
      if (kind == PriceTagKind.best) SCommon.bestPrice,
      ?caption,
    ];

    final semantics = [
      text ?? (missing ? value : SCommon.price(value)),
      ?caption,
      if (kind == PriceTagKind.best) SCommon.bestPrice,
      if (kind == PriceTagKind.muted) SCommon.demoPrice,
    ].join(', ');

    final tag = CustomPaint(
      painter: _TagPainter(
        fill: outline ? null : colors.tag,
        border: outline ? theme.colorScheme.outline : null,
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(26, 5, Gap.md, 5),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final label in labels)
              Text(label, style: theme.textTheme.labelMedium!.copyWith(color: ink)),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                value,
                style: theme.textTheme.titleSmall!.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w800,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ],
        ),
      ),
    );

    final duration = motion(context, Dur.fill);
    return Semantics(
      container: true,
      label: semantics,
      excludeSemantics: true,
      child: duration == Duration.zero
          ? tag
          : TweenAnimationBuilder<double>(
              tween: Tween(begin: 0.92, end: 1),
              duration: duration,
              curve: Dur.fillCurve,
              builder: (context, scale, child) =>
                  Transform.scale(scale: scale, alignment: Alignment.centerLeft, child: child),
              child: tag,
            ),
    );
  }
}

class _TagPainter extends CustomPainter {
  const _TagPainter({this.fill, this.border});

  final Color? fill;
  final Color? border;

  @override
  void paint(Canvas canvas, Size size) {
    const cut = 14.0;
    const r = 6.0;
    final w = size.width;
    final h = size.height;
    final outline = Path()
      ..moveTo(cut, 0)
      ..lineTo(w - r, 0)
      ..quadraticBezierTo(w, 0, w, r)
      ..lineTo(w, h - r)
      ..quadraticBezierTo(w, h, w - r, h)
      ..lineTo(r, h)
      ..quadraticBezierTo(0, h, 0, h - r)
      ..lineTo(0, cut)
      ..close();
    final hole = Path()..addOval(Rect.fromCircle(center: const Offset(13, 13), radius: 3.5));

    if (fill != null) {
      canvas.drawPath(
        Path.combine(PathOperation.difference, outline, hole),
        Paint()..color = fill!,
      );
    }
    if (border != null) {
      final stroke = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..color = border!;
      canvas
        ..drawPath(outline, stroke)
        ..drawPath(hole, stroke);
    }
  }

  @override
  bool shouldRepaint(_TagPainter old) => old.fill != fill || old.border != border;
}
