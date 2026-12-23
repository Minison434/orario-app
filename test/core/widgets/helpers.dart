import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/theme/app_theme.dart';

final themes = {'light': AppTheme.light, 'dark': AppTheme.dark};

/// A screen of [width] with the app theme.
Widget host(
  Widget child, {
  ThemeData? theme,
  double textScale = 1,
  bool disableAnimations = false,
  bool scroll = true,
}) =>
    MaterialApp(
      theme: theme ?? AppTheme.light(),
      builder: (context, app) => MediaQuery(
        data: MediaQuery.of(context).copyWith(
          textScaler: TextScaler.linear(textScale),
          disableAnimations: disableAnimations,
        ),
        child: app!,
      ),
      home: scroll
          ? Scaffold(body: SingleChildScrollView(child: child))
          : Scaffold(body: child),
    );

void useScreen(WidgetTester tester, {double width = 320, double height = 640}) {
  tester.view
    ..devicePixelRatio = 1
    ..physicalSize = Size(width, height);
  addTearDown(tester.view.reset);
}
