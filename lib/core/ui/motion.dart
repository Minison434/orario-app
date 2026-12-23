import 'package:flutter/material.dart';

/// Short, calm animations. All of them are switched off when the person asked
/// the phone to remove animations (accessibility), and none is longer than
/// a quarter of a second.
const motionFast = Duration(milliseconds: 180);
const motionMedium = Duration(milliseconds: 240);

/// [d], or no time at all when animations are turned off.
Duration motion(BuildContext context, [Duration d = motionMedium]) =>
    MediaQuery.disableAnimationsOf(context) ? Duration.zero : d;

/// Shows [child] and fades the old value out when [child]'s [valueKey] changes:
/// for numbers that change by a tap (portions, sums).
class SoftSwitcher extends StatelessWidget {
  const SoftSwitcher({
    super.key,
    required this.valueKey,
    required this.child,
    this.alignment = Alignment.center,
  });

  /// What identifies the shown value, for example the text itself.
  final Object valueKey;
  final Widget child;

  /// How the old and the new value are laid over each other.
  final AlignmentGeometry alignment;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: motion(context, motionFast),
        transitionBuilder: (c, a) => FadeTransition(opacity: a, child: c),
        layoutBuilder: (current, previous) => Stack(
          alignment: alignment,
          children: [...previous, ?current],
        ),
        child: KeyedSubtree(key: ValueKey(valueKey), child: child),
      );
}

/// Fades its child in when it first appears (a dish added to the plan).
class FadeIn extends StatelessWidget {
  const FadeIn({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final d = motion(context);
    if (d == Duration.zero) return child;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: d,
      curve: Curves.easeOut,
      builder: (context, v, c) => Opacity(opacity: v, child: c),
      child: child,
    );
  }
}

/// Grows or shrinks smoothly when its content changes size (a list that opens).
class SoftSize extends StatelessWidget {
  const SoftSize({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final d = motion(context);
    // AnimatedSize with no time is not allowed to change size while laying out.
    if (d == Duration.zero) return child;
    return AnimatedSize(
      duration: d,
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}
