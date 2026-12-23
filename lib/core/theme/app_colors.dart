import 'package:flutter/material.dart';

/// Colours of the design that have no role in [ColorScheme].
@immutable
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.tag,
    required this.onTag,
    required this.hero,
    required this.onHero,
    required this.warnContainer,
    required this.onWarnContainer,
    required this.card,
    required this.sunken,
    required this.highlight,
    required this.hairline,
  });

  /// The yellow price tag. Yellow means money and nothing else.
  final Color tag;
  final Color onTag;

  /// The one dark green card of a screen.
  final Color hero;
  final Color onHero;

  final Color warnContainer;
  final Color onWarnContainer;

  /// A card on the background.
  final Color card;

  /// A sunken block: groups of settings, input fields.
  final Color sunken;

  /// A highlighted block: badges, tracks, skeletons.
  final Color highlight;

  /// Decorative thin lines; carries no meaning.
  final Color hairline;

  static const light = AppColors(
    tag: Color(0xFFFFD447),
    onTag: Color(0xFF2B2200),
    hero: Color(0xFF1F4D2B),
    onHero: Color(0xFFF4F8EE),
    warnContainer: Color(0xFFFFEBC2),
    onWarnContainer: Color(0xFF6B4300),
    card: Color(0xFFFFFFFF),
    sunken: Color(0xFFF3EDE0),
    highlight: Color(0xFFE9E1D0),
    hairline: Color(0xFFDDD5C4),
  );

  static const dark = AppColors(
    tag: Color(0xFFFFD447),
    onTag: Color(0xFF2B2200),
    hero: Color(0xFF1F4D2B),
    onHero: Color(0xFFF4F8EE),
    warnContainer: Color(0xFF4A3200),
    onWarnContainer: Color(0xFFFFDD9B),
    card: Color(0xFF1A1E17),
    sunken: Color(0xFF0C0E0A),
    highlight: Color(0xFF262B22),
    hairline: Color(0xFF33392F),
  );

  /// The colours of the current theme; chosen by brightness if the theme does
  /// not carry the extension (a bare `ThemeData` in a test).
  static AppColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColors>() ?? (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AppColors copyWith({
    Color? tag,
    Color? onTag,
    Color? hero,
    Color? onHero,
    Color? warnContainer,
    Color? onWarnContainer,
    Color? card,
    Color? sunken,
    Color? highlight,
    Color? hairline,
  }) =>
      AppColors(
        tag: tag ?? this.tag,
        onTag: onTag ?? this.onTag,
        hero: hero ?? this.hero,
        onHero: onHero ?? this.onHero,
        warnContainer: warnContainer ?? this.warnContainer,
        onWarnContainer: onWarnContainer ?? this.onWarnContainer,
        card: card ?? this.card,
        sunken: sunken ?? this.sunken,
        highlight: highlight ?? this.highlight,
        hairline: hairline ?? this.hairline,
      );

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return AppColors(
      tag: mix(tag, other.tag),
      onTag: mix(onTag, other.onTag),
      hero: mix(hero, other.hero),
      onHero: mix(onHero, other.onHero),
      warnContainer: mix(warnContainer, other.warnContainer),
      onWarnContainer: mix(onWarnContainer, other.onWarnContainer),
      card: mix(card, other.card),
      sunken: mix(sunken, other.sunken),
      highlight: mix(highlight, other.highlight),
      hairline: mix(hairline, other.hairline),
    );
  }
}
