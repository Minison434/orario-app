import 'package:flutter/material.dart';

/// Spacing on a 4 dp grid and the fixed layout sizes.
abstract final class Gap {
  static const xs = 4.0;
  static const sm = 8.0;
  static const md = 12.0;
  static const lg = 16.0;
  static const xl = 20.0;
  static const x2 = 24.0;
  static const x3 = 32.0;
  static const x4 = 48.0;

  /// Width from which the screen padding grows.
  static const wideBreakpoint = 600.0;

  /// The content column is never wider than this and is centred.
  static const contentMaxWidth = 640.0;

  /// Smallest height of anything that can be tapped.
  static const minTouch = 48.0;

  /// Horizontal screen padding for a screen [width].
  static double screen(double width) => width >= wideBreakpoint ? x2 : lg;
}

/// Corner radii. Buttons and chips are fully round (stadium).
abstract final class Radii {
  static const badge = 8.0;
  static const field = 12.0;
  static const thumb = 12.0;
  static const card = 16.0;
  static const hero = 24.0;
  static const sheet = 28.0;
}

/// Durations and curves. Pass durations through `motion()` so that they become
/// zero when the person asked the phone to remove animations.
abstract final class Dur {
  /// Press feedback and chip state.
  static const press = Duration(milliseconds: 120);
  static const pressCurve = Curves.easeOut;

  /// A changed number, a block that opens.
  static const change = Duration(milliseconds: 200);
  static const changeCurve = Curves.easeOutCubic;

  /// A bar that fills, a price tag that appears.
  static const fill = Duration(milliseconds: 320);
  static const fillCurve = Curves.easeOutCubic;

  /// The "bought" mark: the check first, then [move].
  static const check = Duration(milliseconds: 200);
  static const move = Duration(milliseconds: 240);
  static const moveCurve = Curves.easeInOut;

  /// One half of the loading skeleton pulse.
  static const pulse = Duration(milliseconds: 900);
}

/// Soft shadows of the light theme. The dark theme has none: there surfaces are
/// separated by colour and a hairline.
abstract final class Shadows {
  /// A card lying on the paper.
  static List<BoxShadow> e1(Brightness brightness) => brightness == Brightness.dark
      ? const []
      : const [
          BoxShadow(color: Color.fromRGBO(27, 39, 29, 0.06), offset: Offset(0, 1), blurRadius: 2),
          BoxShadow(color: Color.fromRGBO(27, 39, 29, 0.05), offset: Offset(0, 4), blurRadius: 12),
        ];

  /// Floating things: the action bar, sheets.
  static List<BoxShadow> e2(Brightness brightness) => brightness == Brightness.dark
      ? const []
      : const [
          BoxShadow(color: Color.fromRGBO(27, 39, 29, 0.12), offset: Offset(0, 8), blurRadius: 24),
        ];
}
