import 'package:flutter/cupertino.dart' show CupertinoPageTransitionsBuilder;
import 'package:flutter/material.dart';

import 'app_colors.dart';
import 'app_text.dart';
import 'tokens.dart';

/// Single place for the app theme, "market and schedule": market green on warm
/// paper, a tomato accent, a yellow price tag. Manrope for text, Unbounded for
/// a few display strings. Light and dark.
abstract final class AppTheme {
  static const fontFamily = 'Manrope';

  /// Corner radius of cards.
  static const cardRadius = Radii.card;

  static ThemeData light() => _build(_lightScheme, AppColors.light);

  static ThemeData dark() => _build(_darkScheme, AppColors.dark);

  /// The theme inside a hero card: the card is dark green in both themes, so
  /// text, bars and buttons on it use light colours.
  static ThemeData onHero(ThemeData base) {
    final colors = base.extension<AppColors>() ??
        (base.brightness == Brightness.dark ? AppColors.dark : AppColors.light);
    final scheme = _darkScheme.copyWith(
      surface: colors.hero,
      onSurface: colors.onHero,
      onSurfaceVariant: const Color(0xFFCFE0CC),
      outline: const Color(0xFF9DBA9F),
      outlineVariant: const Color(0xFF3F6C4A),
    );
    return _build(
      scheme,
      AppColors.dark.copyWith(
        hero: colors.hero,
        onHero: colors.onHero,
        card: const Color(0xFF2A5B37),
        sunken: const Color(0xFF173C21),
        highlight: const Color(0xFF356641),
        hairline: const Color(0xFF3F6C4A),
      ),
    ).copyWith(scaffoldBackgroundColor: colors.hero, platform: base.platform);
  }

  static const _lightScheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF2B6638),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFD5EAD2),
    onPrimaryContainer: Color(0xFF123519),
    primaryFixed: Color(0xFFD5EAD2),
    primaryFixedDim: Color(0xFF8DD493),
    onPrimaryFixed: Color(0xFF123519),
    onPrimaryFixedVariant: Color(0xFF204B2A),
    secondary: Color(0xFF5B6152),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: Color(0xFFE6E9DB),
    onSecondaryContainer: Color(0xFF1B1F14),
    secondaryFixed: Color(0xFFE6E9DB),
    secondaryFixedDim: Color(0xFFC3C9B6),
    onSecondaryFixed: Color(0xFF1B1F14),
    onSecondaryFixedVariant: Color(0xFF3A4032),
    tertiary: Color(0xFFB93C1C),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFFFDDD1),
    onTertiaryContainer: Color(0xFF5A1707),
    tertiaryFixed: Color(0xFFFFDDD1),
    tertiaryFixedDim: Color(0xFFFF9D82),
    onTertiaryFixed: Color(0xFF5A1707),
    onTertiaryFixedVariant: Color(0xFF752812),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFFBDAD6),
    onErrorContainer: Color(0xFF5F1410),
    surface: Color(0xFFFBF7EF),
    onSurface: Color(0xFF1B271D),
    onSurfaceVariant: Color(0xFF55615A),
    surfaceDim: Color(0xFFE1D8C4),
    surfaceBright: Color(0xFFFBF7EF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFF7F2E7),
    surfaceContainer: Color(0xFFF3EDE0),
    surfaceContainerHigh: Color(0xFFE9E1D0),
    surfaceContainerHighest: Color(0xFFE1D8C4),
    outline: Color(0xFF7E887F),
    outlineVariant: Color(0xFFDDD5C4),
    shadow: Color(0xFF1B271D),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF2F3A31),
    onInverseSurface: Color(0xFFF1F4EA),
    inversePrimary: Color(0xFF8DD493),
    surfaceTint: Colors.transparent,
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: Color(0xFF8DD493),
    onPrimary: Color(0xFF0A3614),
    primaryContainer: Color(0xFF204B2A),
    onPrimaryContainer: Color(0xFFCBEFCB),
    primaryFixed: Color(0xFFD5EAD2),
    primaryFixedDim: Color(0xFF8DD493),
    onPrimaryFixed: Color(0xFF123519),
    onPrimaryFixedVariant: Color(0xFF204B2A),
    secondary: Color(0xFFC3C9B6),
    onSecondary: Color(0xFF2D3226),
    secondaryContainer: Color(0xFF3A4032),
    onSecondaryContainer: Color(0xFFE6E9DB),
    secondaryFixed: Color(0xFFE6E9DB),
    secondaryFixedDim: Color(0xFFC3C9B6),
    onSecondaryFixed: Color(0xFF1B1F14),
    onSecondaryFixedVariant: Color(0xFF3A4032),
    tertiary: Color(0xFFFF9D82),
    onTertiary: Color(0xFF4C1304),
    tertiaryContainer: Color(0xFF752812),
    onTertiaryContainer: Color(0xFFFFDDD1),
    tertiaryFixed: Color(0xFFFFDDD1),
    tertiaryFixedDim: Color(0xFFFF9D82),
    onTertiaryFixed: Color(0xFF5A1707),
    onTertiaryFixedVariant: Color(0xFF752812),
    error: Color(0xFFF2B8B5),
    onError: Color(0xFF601410),
    errorContainer: Color(0xFF7A1F1A),
    onErrorContainer: Color(0xFFFBDAD6),
    surface: Color(0xFF11140F),
    onSurface: Color(0xFFECEFE5),
    onSurfaceVariant: Color(0xFFA8B2A5),
    surfaceDim: Color(0xFF11140F),
    surfaceBright: Color(0xFF31372D),
    surfaceContainerLowest: Color(0xFF0C0E0A),
    surfaceContainerLow: Color(0xFF1A1E17),
    surfaceContainer: Color(0xFF1F231C),
    surfaceContainerHigh: Color(0xFF262B22),
    surfaceContainerHighest: Color(0xFF31372D),
    outline: Color(0xFF7B8678),
    outlineVariant: Color(0xFF33392F),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFECEFE5),
    onInverseSurface: Color(0xFF1B271D),
    inversePrimary: Color(0xFF2B6638),
    surfaceTint: Colors.transparent,
  );

  /// The type scale: size and line height in logical pixels, weight.
  /// Nothing is smaller than 12.
  static TextTheme _textTheme(ColorScheme scheme) {
    final base = ThemeData(brightness: scheme.brightness).textTheme.apply(
          fontFamily: fontFamily,
          bodyColor: scheme.onSurface,
          displayColor: scheme.onSurface,
        );
    TextStyle? s(TextStyle? style, FontWeight weight, double size, double line) =>
        style?.copyWith(
          fontWeight: weight,
          fontSize: size,
          height: line / size,
          leadingDistribution: TextLeadingDistribution.even,
        );

    return base.copyWith(
      displayLarge: s(base.displayLarge, FontWeight.w800, 57, 64),
      displayMedium: s(base.displayMedium, FontWeight.w800, 45, 52),
      displaySmall: s(base.displaySmall, FontWeight.w800, 36, 44),
      headlineLarge: s(base.headlineLarge, FontWeight.w800, 32, 40),
      headlineMedium: s(base.headlineMedium, FontWeight.w800, 28, 36),
      headlineSmall: s(base.headlineSmall, FontWeight.w800, 24, 30),
      titleLarge: s(base.titleLarge, FontWeight.w800, 20, 26),
      titleMedium: s(base.titleMedium, FontWeight.w700, 16, 22),
      titleSmall: s(base.titleSmall, FontWeight.w700, 14, 20),
      bodyLarge: s(base.bodyLarge, FontWeight.w500, 16, 24),
      bodyMedium: s(base.bodyMedium, FontWeight.w500, 14, 20),
      bodySmall: s(base.bodySmall, FontWeight.w500, 12, 16),
      labelLarge: s(base.labelLarge, FontWeight.w700, 14, 18),
      labelMedium: s(base.labelMedium, FontWeight.w600, 12, 16),
      labelSmall: s(base.labelSmall, FontWeight.w600, 12, 16),
    );
  }

  static ThemeData _build(ColorScheme scheme, AppColors colors) {
    final text = _textTheme(scheme);
    final display = AppText.from(scheme);
    final isDark = scheme.brightness == Brightness.dark;
    final hairline = BorderSide(color: colors.hairline);

    OutlineInputBorder field(Color color, [double width = 1]) => OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(Radii.field)),
          borderSide: BorderSide(color: color, width: width),
        );

    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      extensions: [colors, display],
      scaffoldBackgroundColor: scheme.surface,
      fontFamily: fontFamily,
      textTheme: text,
      visualDensity: VisualDensity.standard,
      materialTapTargetSize: MaterialTapTargetSize.padded,
      pageTransitionsTheme: const PageTransitionsTheme(builders: {
        TargetPlatform.android: FadeForwardsPageTransitionsBuilder(),
        TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
      }),
      appBarTheme: AppBarTheme(
        backgroundColor: scheme.surface,
        foregroundColor: scheme.onSurface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: display.screenTitleCollapsed,
        titleSpacing: Gap.lg,
      ),
      cardTheme: CardThemeData(
        color: colors.card,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(Radii.card)),
          side: hairline,
        ),
        clipBehavior: Clip.antiAlias,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: colors.card,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        indicatorColor: scheme.primaryContainer,
        indicatorShape: const StadiumBorder(),
        height: 72,
        // No side padding: five destinations must fit a 320 dp screen.
        labelPadding: const EdgeInsets.only(top: Gap.xs),
        iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
              size: 24,
              color: states.contains(WidgetState.selected)
                  ? scheme.onPrimaryContainer
                  : scheme.onSurfaceVariant,
            )),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return text.labelMedium?.copyWith(
            fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            color: selected ? scheme.onSurface : scheme.onSurfaceVariant,
            overflow: TextOverflow.ellipsis,
          );
        }),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          textStyle: WidgetStatePropertyAll(text.labelLarge),
          backgroundColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected) ? scheme.primaryContainer : colors.card),
          foregroundColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.disabled)) {
              return scheme.onSurface.withValues(alpha: 0.38);
            }
            return states.contains(WidgetState.selected)
                ? scheme.onPrimaryContainer
                : scheme.onSurface;
          }),
          side: WidgetStatePropertyAll(BorderSide(color: scheme.outline)),
          visualDensity: VisualDensity.standard,
        ),
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        side: hairline,
        backgroundColor: colors.card,
        selectedColor: scheme.primaryContainer,
        labelStyle: text.labelLarge,
        secondaryLabelStyle: text.labelLarge?.copyWith(color: scheme.onPrimaryContainer),
        iconTheme: IconThemeData(size: 20, color: scheme.onSurfaceVariant),
        showCheckmark: false,
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: WidgetStatePropertyAll(colors.sunken),
        side: WidgetStatePropertyAll(hairline),
        shape: const WidgetStatePropertyAll(StadiumBorder()),
        textStyle: WidgetStatePropertyAll(text.bodyLarge),
        hintStyle: WidgetStatePropertyAll(
            text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant)),
        padding: const WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: Gap.lg)),
      ),
      // No colours here: FilledButton.tonal shares this theme.
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          minimumSize: const Size(48, 52),
          padding: const EdgeInsets.symmetric(horizontal: Gap.x2, vertical: Gap.md),
          shape: const StadiumBorder(),
          textStyle: text.labelLarge,
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(48, 48),
          shape: const StadiumBorder(),
          side: BorderSide(color: scheme.outline),
          textStyle: text.labelLarge,
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          minimumSize: const Size(48, 48),
          textStyle: text.labelLarge,
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: scheme.primary,
        foregroundColor: scheme.onPrimary,
        elevation: isDark ? 0 : 4,
        focusElevation: isDark ? 0 : 4,
        hoverElevation: isDark ? 0 : 6,
        highlightElevation: isDark ? 0 : 6,
        shape: const StadiumBorder(),
        extendedTextStyle: text.labelLarge,
      ),
      inputDecorationTheme: InputDecorationThemeData(
        filled: true,
        fillColor: colors.sunken,
        border: field(scheme.outline),
        enabledBorder: field(scheme.outline),
        focusedBorder: field(scheme.primary, 2),
        errorBorder: field(scheme.error),
        focusedErrorBorder: field(scheme.error, 2),
        disabledBorder: field(colors.hairline),
        contentPadding: const EdgeInsets.symmetric(horizontal: Gap.lg, vertical: 14),
        hintStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        labelStyle: text.bodyLarge?.copyWith(color: scheme.onSurfaceVariant),
        errorMaxLines: 3,
        helperMaxLines: 3,
      ),
      dialogTheme: DialogThemeData(
        backgroundColor: isDark ? colors.highlight : colors.card,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.sheet)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: isDark ? colors.card : scheme.surface,
        modalBackgroundColor: isDark ? colors.card : scheme.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: scheme.outline,
        dragHandleSize: const Size(36, 4),
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(Radii.sheet)),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: scheme.onSurfaceVariant,
        titleTextStyle: text.titleMedium,
        subtitleTextStyle: text.bodyMedium?.copyWith(color: scheme.onSurfaceVariant),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: scheme.inverseSurface,
        contentTextStyle: text.bodyMedium?.copyWith(color: scheme.onInverseSurface),
        actionTextColor: scheme.inversePrimary,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Radii.card)),
        ),
      ),
      dividerTheme: DividerThemeData(color: colors.hairline, space: 1, thickness: 1),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: scheme.primary,
        linearTrackColor: colors.highlight,
      ),
      checkboxTheme: CheckboxThemeData(
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(Gap.xs)),
        ),
        side: BorderSide(color: scheme.outline, width: 2),
      ),
    );
  }
}
