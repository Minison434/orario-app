import 'package:flutter/material.dart';

/// Display styles that Material's [TextTheme] has no place for. Used on a few
/// places of a screen only: the screen title, the main number, the timer.
/// Dish names are never set in them.
@immutable
class AppText extends ThemeExtension<AppText> {
  const AppText({
    required this.heroMoney,
    required this.timer,
    required this.screenTitle,
    required this.screenTitleCollapsed,
    required this.stepNumber,
    required this.question,
    required this.cookStep,
  });

  /// The single switch of the display font. When false every display style
  /// uses the text font in weight 800 with tight letter spacing.
  static const bool useUnbounded = true;

  static const _textFamily = 'Manrope';
  static const displayFamily = useUnbounded ? 'Unbounded' : _textFamily;

  /// Sum of a day, total of a week.
  final TextStyle heroMoney;

  /// The cooking timer.
  final TextStyle timer;

  /// Title of a tab or a screen, expanded.
  final TextStyle screenTitle;

  /// The same title in the pinned header and in [AppBar].
  final TextStyle screenTitleCollapsed;

  /// "Крок 2 / 6".
  final TextStyle stepNumber;

  /// An onboarding question.
  final TextStyle question;

  /// Text of a step in cooking mode (text font).
  final TextStyle cookStep;

  factory AppText.from(ColorScheme scheme) {
    TextStyle display(FontWeight weight, double size, double line) => TextStyle(
          inherit: true,
          fontFamily: displayFamily,
          fontWeight: useUnbounded ? weight : FontWeight.w800,
          fontSize: size,
          height: line / size,
          letterSpacing: useUnbounded ? 0 : -size * 0.02,
          leadingDistribution: TextLeadingDistribution.even,
          color: scheme.onSurface,
        );

    return AppText(
      heroMoney: display(FontWeight.w600, 34, 40),
      timer: display(FontWeight.w500, 56, 60),
      screenTitle: display(FontWeight.w600, 26, 32),
      screenTitleCollapsed: display(FontWeight.w600, 18, 24),
      stepNumber: display(FontWeight.w600, 14, 18),
      question: display(FontWeight.w600, 22, 28),
      cookStep: TextStyle(
        fontFamily: _textFamily,
        fontWeight: FontWeight.w700,
        fontSize: 24,
        height: 34 / 24,
        leadingDistribution: TextLeadingDistribution.even,
        color: scheme.onSurface,
      ),
    );
  }

  static AppText of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppText>() ?? AppText.from(theme.colorScheme);
  }

  @override
  AppText copyWith({
    TextStyle? heroMoney,
    TextStyle? timer,
    TextStyle? screenTitle,
    TextStyle? screenTitleCollapsed,
    TextStyle? stepNumber,
    TextStyle? question,
    TextStyle? cookStep,
  }) =>
      AppText(
        heroMoney: heroMoney ?? this.heroMoney,
        timer: timer ?? this.timer,
        screenTitle: screenTitle ?? this.screenTitle,
        screenTitleCollapsed: screenTitleCollapsed ?? this.screenTitleCollapsed,
        stepNumber: stepNumber ?? this.stepNumber,
        question: question ?? this.question,
        cookStep: cookStep ?? this.cookStep,
      );

  @override
  AppText lerp(ThemeExtension<AppText>? other, double t) {
    if (other is! AppText) return this;
    TextStyle mix(TextStyle a, TextStyle b) => TextStyle.lerp(a, b, t)!;
    return AppText(
      heroMoney: mix(heroMoney, other.heroMoney),
      timer: mix(timer, other.timer),
      screenTitle: mix(screenTitle, other.screenTitle),
      screenTitleCollapsed: mix(screenTitleCollapsed, other.screenTitleCollapsed),
      stepNumber: mix(stepNumber, other.stepNumber),
      question: mix(question, other.question),
      cookStep: mix(cookStep, other.cookStep),
    );
  }
}
