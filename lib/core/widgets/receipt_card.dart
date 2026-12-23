import 'package:flutter/material.dart';

import '../l10n/s_common.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';
import '../ui/motion.dart';

/// One row of a receipt: "name ........ value".
@immutable
class ReceiptLine {
  const ReceiptLine(this.label, this.value);

  final String label;
  final String value;
}

/// Totals of a period drawn as a shop receipt: a jagged top edge and dotted
/// leaders.
class ReceiptCard extends StatefulWidget {
  const ReceiptCard({
    super.key,
    required this.title,
    required this.lines,
    this.total,
    this.footnote,
    this.collapsible = false,
    this.initiallyExpanded = true,
  });

  final String title;
  final List<ReceiptLine> lines;
  final ReceiptLine? total;

  /// For example where the prices come from.
  final String? footnote;
  final bool collapsible;

  /// Matters only when [collapsible].
  final bool initiallyExpanded;

  @override
  State<ReceiptCard> createState() => _ReceiptCardState();
}

class _ReceiptCardState extends State<ReceiptCard> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = theme.textTheme;
    final colors = AppColors.of(context);
    final expanded = !widget.collapsible || _expanded;
    final total = widget.total;
    // The total repeats the title (e.g. "Залишок бюджету"): the open header names the whole card instead.
    final repeated = widget.collapsible && expanded && total?.label == widget.title;

    final chevron = Icon(
      expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
      size: 24,
      color: theme.colorScheme.onSurfaceVariant,
    );

    Widget header = expanded
        ? Row(children: [
            Expanded(child: Text(repeated ? SCommon.calculation : widget.title, style: text.titleMedium)),
            if (widget.collapsible) chevron,
          ])
        : Row(children: [
            Expanded(
              child: _Pair(
                label: widget.title,
                value: total?.value ?? '',
                labelStyle: text.titleMedium!,
                valueStyle: text.titleMedium!,
                dots: false,
              ),
            ),
            const SizedBox(width: Gap.xs),
            chevron,
          ]);

    header = Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: Gap.minTouch),
        child: Align(alignment: Alignment.centerLeft, heightFactor: 1, child: header),
      ),
    );
    if (widget.collapsible) {
      header = Semantics(
        container: true,
        button: true,
        expanded: _expanded,
        hint: _expanded ? SCommon.collapse : SCommon.expand,
        child: InkWell(onTap: () => setState(() => _expanded = !_expanded), child: header),
      );
    }

    final body = Padding(
      padding: const EdgeInsets.symmetric(horizontal: Gap.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final line in widget.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: _Pair(
                label: line.label,
                value: line.value,
                labelStyle: text.bodyMedium!,
                valueStyle: text.titleSmall!,
              ),
            ),
          if (total != null) ...[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: Gap.sm),
              child: Divider(),
            ),
            _Pair(
              label: total.label,
              value: total.value,
              labelStyle: text.titleMedium!,
              valueStyle: text.titleLarge!,
              dots: false,
            ),
          ],
          if (widget.footnote != null) ...[
            const SizedBox(height: Gap.sm),
            Text(
              widget.footnote!,
              style: text.bodySmall!.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );

    return CustomPaint(
      painter: _PaperPainter(
        color: colors.card,
        shadows: Shadows.e1(theme.brightness),
        border: theme.brightness == Brightness.dark ? colors.hairline : null,
      ),
      child: ClipPath(
        clipper: const _PaperClipper(),
        child: Material(
          type: MaterialType.transparency,
          child: Padding(
            padding: const EdgeInsets.only(top: Gap.sm),
            child: SoftSize(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  header,
                  if (expanded) body,
                  SizedBox(height: expanded ? Gap.lg : Gap.xs),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A label and a value with a dotted leader between them. A long label wraps;
/// a value too wide to share the line goes under the label.
class _Pair extends StatelessWidget {
  const _Pair({
    required this.label,
    required this.value,
    required this.labelStyle,
    required this.valueStyle,
    this.dots = true,
  });

  final String label;
  final String value;
  final TextStyle labelStyle;
  final TextStyle valueStyle;
  final bool dots;

  @override
  Widget build(BuildContext context) {
    final style = valueStyle.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    final scaler = MediaQuery.textScalerOf(context);
    final dotColor = Theme.of(context).colorScheme.outline;

    return LayoutBuilder(builder: (context, box) {
      final painter = TextPainter(
        text: TextSpan(text: value, style: DefaultTextStyle.of(context).style.merge(style)),
        textDirection: Directionality.of(context),
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final valueWidth = painter.width.ceilToDouble();
      painter.dispose();

      const leader = 20.0;
      final labelWidth = box.maxWidth - valueWidth - leader - Gap.sm * 2;
      if (labelWidth < box.maxWidth * 0.4) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(label, style: labelStyle),
            Text(value, style: style, textAlign: TextAlign.end),
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: labelWidth),
            child: Text(label, style: labelStyle),
          ),
          const SizedBox(width: Gap.sm),
          Expanded(
            child: dots
                ? CustomPaint(
                    size: Size(leader, scaler.scale(valueStyle.fontSize!)),
                    painter: _DotsPainter(dotColor),
                  )
                : const SizedBox(),
          ),
          const SizedBox(width: Gap.sm),
          Text(value, style: style, maxLines: 1, softWrap: false),
        ],
      );
    });
  }
}

class _DotsPainter extends CustomPainter {
  const _DotsPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color.withValues(alpha: 0.7);
    for (var x = 1.0; x < size.width; x += 6) {
      canvas.drawCircle(Offset(x, size.height - 2), 1, paint);
    }
  }

  @override
  bool shouldRepaint(_DotsPainter old) => old.color != color;
}

/// The receipt shape: teeth along the top, rounded bottom corners.
Path _paperPath(Size size) {
  const tooth = 6.0;
  const radius = Radii.card;
  final w = size.width;
  final h = size.height;
  final count = (w / 14).floor().clamp(1, 1000);
  final step = w / count;
  final path = Path()..moveTo(0, tooth);
  for (var i = 0; i < count; i++) {
    path
      ..lineTo(step * i + step / 2, 0)
      ..lineTo(step * (i + 1), tooth);
  }
  return path
    ..lineTo(w, h - radius)
    ..quadraticBezierTo(w, h, w - radius, h)
    ..lineTo(radius, h)
    ..quadraticBezierTo(0, h, 0, h - radius)
    ..close();
}

class _PaperClipper extends CustomClipper<Path> {
  const _PaperClipper();

  @override
  Path getClip(Size size) => _paperPath(size);

  @override
  bool shouldReclip(_PaperClipper oldClipper) => false;
}

class _PaperPainter extends CustomPainter {
  const _PaperPainter({required this.color, required this.shadows, this.border});

  final Color color;
  final List<BoxShadow> shadows;
  final Color? border;

  @override
  void paint(Canvas canvas, Size size) {
    final path = _paperPath(size);
    for (final shadow in shadows) {
      canvas.drawPath(path.shift(shadow.offset), shadow.toPaint());
    }
    canvas.drawPath(path, Paint()..color = color);
    if (border != null) {
      canvas.drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = border!,
      );
    }
  }

  @override
  bool shouldRepaint(_PaperPainter old) =>
      old.color != color || old.border != border || old.shadows != shadows;
}
