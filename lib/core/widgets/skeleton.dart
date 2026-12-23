import 'package:flutter/material.dart';

import '../l10n/s_common.dart';
import '../theme/app_colors.dart';
import '../theme/tokens.dart';

/// A grey shape in place of content that is loading. It pulses quietly and is
/// still when animations are removed.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.width, this.height = 16, this.radius = Radii.field});

  /// Null takes all the width; then the parent must limit it.
  final double? width;
  final double height;
  final double radius;

  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse =
      AnimationController(vsync: this, duration: Dur.pulse, value: 1);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _pulse
        ..stop()
        ..value = 1;
    } else if (!_pulse.isAnimating) {
      _pulse.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
        opacity: _pulse.drive(Tween(begin: 0.5, end: 1)),
        child: Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            color: AppColors.of(context).highlight,
            borderRadius: BorderRadius.circular(widget.radius),
          ),
        ),
      );
}

/// Placeholder rows shaped like a list of dishes.
class SkeletonList extends StatelessWidget {
  const SkeletonList({super.key, this.count = 4});

  final int count;

  @override
  Widget build(BuildContext context) => Semantics(
        label: SCommon.loading,
        child: SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          padding: const EdgeInsets.all(Gap.lg),
          child: Column(
            children: [
              for (var i = 0; i < count; i++)
                const Padding(
                  padding: EdgeInsets.only(bottom: Gap.md),
                  child: Row(
                    children: [
                      Skeleton(width: 56, height: 56),
                      SizedBox(width: Gap.md),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            FractionallySizedBox(widthFactor: 0.8, child: Skeleton()),
                            SizedBox(height: Gap.sm),
                            FractionallySizedBox(
                              widthFactor: 0.5,
                              child: Skeleton(height: 12),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
}
