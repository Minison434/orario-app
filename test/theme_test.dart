import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/theme/app_colors.dart';
import 'package:my_app/core/theme/app_text.dart';
import 'package:my_app/core/theme/app_theme.dart';

/// WCAG relative luminance and contrast ratio.
double _lum(Color c) {
  double ch(double v) => v <= 0.03928 ? v / 12.92 : math.pow((v + 0.055) / 1.055, 2.4).toDouble();
  return 0.2126 * ch(c.r) + 0.7152 * ch(c.g) + 0.0722 * ch(c.b);
}

double contrast(Color a, Color b) {
  final l1 = _lum(a);
  final l2 = _lum(b);
  final hi = math.max(l1, l2);
  final lo = math.min(l1, l2);
  return (hi + 0.05) / (lo + 0.05);
}

void main() {
  group('contrast (WCAG AA: 4.5 for text, 3 for borders and icons)', () {
    final themes = {
      'light': (AppTheme.light(), AppColors.light),
      'dark': (AppTheme.dark(), AppColors.dark),
    };
    for (final entry in themes.entries) {
      final s = entry.value.$1.colorScheme;
      final c = entry.value.$2;
      // Every pair of the two palette tables of the design.
      final text = <String, (Color, Color)>{
        for (final bg in {
          'surface': s.surface,
          'card': c.card,
          'sunken': c.sunken,
          'highlight': c.highlight,
        }.entries) ...{
          'onSurface / ${bg.key}': (s.onSurface, bg.value),
          'onSurfaceVariant / ${bg.key}': (s.onSurfaceVariant, bg.value),
        },
        'onPrimary / primary': (s.onPrimary, s.primary),
        'primary / surface': (s.primary, s.surface),
        'primary / card': (s.primary, c.card),
        'onPrimaryContainer / primaryContainer': (s.onPrimaryContainer, s.primaryContainer),
        'onSecondary / secondary': (s.onSecondary, s.secondary),
        'onSecondaryContainer / secondaryContainer':
            (s.onSecondaryContainer, s.secondaryContainer),
        'onTertiary / tertiary': (s.onTertiary, s.tertiary),
        'tertiary / surface': (s.tertiary, s.surface),
        'tertiary / card': (s.tertiary, c.card),
        'onTertiaryContainer / tertiaryContainer': (s.onTertiaryContainer, s.tertiaryContainer),
        'onTag / tag': (c.onTag, c.tag),
        'onHero / hero': (c.onHero, c.hero),
        'tag / hero': (c.tag, c.hero),
        'onWarnContainer / warnContainer': (c.onWarnContainer, c.warnContainer),
        'onError / error': (s.onError, s.error),
        'error / surface': (s.error, s.surface),
        'error / card': (s.error, c.card),
        'onErrorContainer / errorContainer': (s.onErrorContainer, s.errorContainer),
        'onInverseSurface / inverseSurface': (s.onInverseSurface, s.inverseSurface),
        'inversePrimary / inverseSurface': (s.inversePrimary, s.inverseSurface),
      };
      // Light: the sunken primary pair of the table.
      if (entry.key == 'light') text['primary / sunken'] = (s.primary, c.sunken);
      final borders = <String, (Color, Color)>{
        'outline / surface': (s.outline, s.surface),
        'outline / card': (s.outline, c.card),
      };

      for (final group in [(text, 4.5), (borders, 3.0)]) {
        for (final p in group.$1.entries) {
          test('${entry.key}: ${p.key}', () {
            final ratio = contrast(p.value.$1, p.value.$2);
            expect(ratio, greaterThanOrEqualTo(group.$2), reason: ratio.toStringAsFixed(2));
          });
        }
      }

      test('${entry.key}: text inside a hero card', () {
        final h = AppTheme.onHero(entry.value.$1).colorScheme;
        for (final fg in [h.onSurface, h.onSurfaceVariant, h.primary, h.tertiary]) {
          expect(contrast(fg, c.hero), greaterThanOrEqualTo(4.5));
        }
        expect(contrast(h.onPrimary, h.primary), greaterThanOrEqualTo(4.5));
      });
    }
  });

  group('theme setup', () {
    test('uses Manrope everywhere and Material 3', () {
      for (final t in [AppTheme.light(), AppTheme.dark()]) {
        expect(t.useMaterial3, isTrue);
        expect(t.textTheme.bodyMedium?.fontFamily, AppTheme.fontFamily);
        expect(t.textTheme.headlineSmall?.fontFamily, AppTheme.fontFamily);
        expect(t.textTheme.titleMedium?.fontWeight, FontWeight.w700);
      }
    });

    test('type scale follows the design table', () {
      final t = AppTheme.light().textTheme;
      void check(TextStyle? style, FontWeight weight, double size, double line) {
        expect(style?.fontWeight, weight);
        expect(style?.fontSize, size);
        expect(style!.height! * size, closeTo(line, 0.001));
      }

      check(t.headlineSmall, FontWeight.w800, 24, 30);
      check(t.titleLarge, FontWeight.w800, 20, 26);
      check(t.titleMedium, FontWeight.w700, 16, 22);
      check(t.titleSmall, FontWeight.w700, 14, 20);
      check(t.bodyLarge, FontWeight.w500, 16, 24);
      check(t.bodyMedium, FontWeight.w500, 14, 20);
      check(t.bodySmall, FontWeight.w500, 12, 16);
      check(t.labelLarge, FontWeight.w700, 14, 18);
      check(t.labelMedium, FontWeight.w600, 12, 16);
      for (final style in [t.labelSmall, t.labelMedium, t.bodySmall]) {
        expect(style!.fontSize, greaterThanOrEqualTo(12));
      }

      final d = AppText.from(AppTheme.light().colorScheme);
      check(d.heroMoney, FontWeight.w600, 34, 40);
      check(d.timer, FontWeight.w500, 56, 60);
      check(d.screenTitle, FontWeight.w600, 26, 32);
      check(d.screenTitleCollapsed, FontWeight.w600, 18, 24);
      check(d.stepNumber, FontWeight.w600, 14, 18);
      check(d.question, FontWeight.w600, 22, 28);
      check(d.cookStep, FontWeight.w700, 24, 34);
      expect(d.screenTitle.fontFamily, AppText.displayFamily);
      expect(d.cookStep.fontFamily, AppTheme.fontFamily);

      final bar = AppTheme.light().appBarTheme.titleTextStyle;
      expect(bar?.fontSize, 18);
      expect(bar?.fontFamily, AppText.displayFamily);
    });

    test('light and dark differ and use the palette of the design', () {
      final l = AppTheme.light().colorScheme;
      final d = AppTheme.dark().colorScheme;
      expect(l.brightness, Brightness.light);
      expect(d.brightness, Brightness.dark);
      expect(l.surface, const Color(0xFFFBF7EF));
      expect(d.surface, const Color(0xFF11140F));
      expect(l.primary, const Color(0xFF2B6638));
      expect(d.primary, const Color(0xFF8DD493));
      expect(l.tertiary, const Color(0xFFB93C1C));
      expect(d.tertiary, const Color(0xFFFF9D82));
      expect(l.surfaceContainerLowest, AppColors.light.card);
      expect(l.surfaceContainer, AppColors.light.sunken);
      expect(l.surfaceContainerHigh, AppColors.light.highlight);
      expect(d.surfaceContainerLow, AppColors.dark.card);
      expect(d.surfaceContainerLowest, AppColors.dark.sunken);
      expect(d.surfaceContainerHigh, AppColors.dark.highlight);
      expect(AppTheme.light().extension<AppColors>(), AppColors.light);
      expect(AppTheme.dark().extension<AppColors>(), AppColors.dark);
      expect(AppTheme.cardRadius, 16);
    });

    test('touch targets stay at least 48 dp', () {
      final t = AppTheme.light();
      expect(t.filledButtonTheme.style?.minimumSize?.resolve({})?.height, greaterThanOrEqualTo(48));
      expect(t.outlinedButtonTheme.style?.minimumSize?.resolve({})?.height, greaterThanOrEqualTo(48));
      expect(t.textButtonTheme.style?.minimumSize?.resolve({})?.height, greaterThanOrEqualTo(48));
    });
  });
}
