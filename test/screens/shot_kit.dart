// Shared kit for the screenshot generator: one call registers one picture
// (light and dark), the harness does the rest. Pictures are only written as PNG,
// no golden comparisons. Not for plain `flutter test` runs.
//
// Env: SHOTS_OUT (output folder; without it every picture is skipped),
// SHOTS_SCREEN (optional: one picture name or prefix), EMOJI_FONT (colour emoji font).
// Print mode: shotStdout = true, no SHOTS_OUT needed;
// every PNG goes to stdout as base64 lines "PNG:<name>_<light|dark>.png:<chunk>".
// shotFilter (optional) is the same as SHOTS_SCREEN and wins over it.
//
// Another worker adds its set as ONE file test/screens/<id>_shots_test.dart:
//
//   import 'package:flutter_test/flutter_test.dart';
//   import 'shot_kit.dart';
//
//   void main() {
//     screenShot('cart', route: '/cart');
//     screenShot('cart_empty', route: '/cart', empty: true);
//   }
//
// Names: file name_light.png and name_dark.png in SHOTS_OUT.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/router/app_router.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/legal/data/consent.dart';
import 'package:my_app/features/own_recipes/data/share_intake.dart';
import 'package:my_app/features/settings/presentation/theme_mode_provider.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_data.dart';

/// Reads a parameter from the environment first, then from --dart-define.
String? shotParam(String name) {
  final fromEnv = Platform.environment[name];
  if (fromEnv != null && fromEnv.isNotEmpty) return fromEnv;
  final fromDefine = switch (name) {
    'SHOTS_OUT' => const String.fromEnvironment('SHOTS_OUT'),
    'SHOTS_SCREEN' => const String.fromEnvironment('SHOTS_SCREEN'),
    'EMOJI_FONT' => const String.fromEnvironment('EMOJI_FONT'),
    _ => '',
  };
  return fromDefine.isEmpty ? null : fromDefine;
}

/// Pixel ratio of every picture: logical size x2, as on a phone.
const double shotPixelRatio = 2;

/// Top and bottom system insets (physical px), as on a phone with a notch.
const shotPadding = FakeViewPadding(top: 2 * 40, bottom: 2 * 24);

/// Print mode: the PNGs go to stdout.
/// Set by the run file, never by hand.
bool shotStdout = false;

/// Picture name or prefix to shoot (same meaning as SHOTS_SCREEN); null = all.
String? shotFilter;

/// Split mode: this run file takes the pictures whose registration number
/// (0, 1, 2... in the order of screenShot calls) gives `index % shotShards == shotShard`.
/// Set by the run files; 1 shard = everything.
int shotShard = 0;
int shotShards = 1;

/// Number of screenShot calls so far in this process (the registration order).
int _registered = 0;

/// Fallback fonts for the pictures: the test engine has no system fonts, so emoji
/// and the apostrophe in «Ім'я» would show as boxes without them.
const _shotFallback = ['Noto Color Emoji', 'Roboto'];

ThemeData _shotTheme(ThemeData base) => base.copyWith(
      textTheme: base.textTheme.apply(fontFamilyFallback: _shotFallback),
      primaryTextTheme: base.primaryTextTheme.apply(fontFamilyFallback: _shotFallback),
      // Chips take their label style from chipTheme (AppTheme sets labelLarge there),
      // so the emoji of the icon picker need the fallback here too.
      chipTheme: base.chipTheme.copyWith(
        labelStyle: (base.chipTheme.labelStyle ?? const TextStyle()).copyWith(fontFamilyFallback: _shotFallback),
      ),
    );

/// The same app shell as OrarioApp (lib/app.dart): clamp textScaler, ShareIntake,
/// router, locale, delegates, theme mode. Only the themes get the emoji fallback and
/// the debug banner is off.
class ShotApp extends ConsumerWidget {
  const ShotApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final config = ref.watch(appConfigProvider);
    return MaterialApp.router(
      title: config.appName,
      debugShowCheckedModeBanner: false,
      theme: _shotTheme(AppTheme.light()),
      darkTheme: _shotTheme(AppTheme.dark()),
      themeMode: ref.watch(themeModeProvider),
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: media.copyWith(textScaler: media.textScaler.clamp(minScaleFactor: 1.0, maxScaleFactor: 1.3)),
          child: DefaultTextStyle(
            style: const TextStyle(fontFamilyFallback: _shotFallback),
            child: ShareIntake(child: child ?? const SizedBox.shrink()),
          ),
        );
      },
      routerConfig: ref.watch(routerProvider),
      locale: const Locale('uk'),
      supportedLocales: const [Locale('uk')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
    );
  }
}

final String _flutterRoot = Platform.environment['FLUTTER_ROOT'] ?? '';

/// Colour emoji font on Windows when EMOJI_FONT is not set.
final String _pcEmojiFont = '${Platform.environment['WINDIR']}/Fonts/seguiemj.ttf';

Future<void> _loadFonts() async {
  final materialFonts = '$_flutterRoot/bin/cache/artifacts/material_fonts';

  Future<ByteData> bytes(String path) async {
    final file = File(path);
    if (!file.existsSync()) {
      throw StateError('shot_kit: font not found: $path. '
          'Set FLUTTER_ROOT to the Flutter SDK; '
          'without the font the pictures would show boxes.');
    }
    final raw = await file.readAsBytes();
    return ByteData.sublistView(Uint8List.fromList(raw));
  }

  final manrope = FontLoader('Manrope')
    ..addFont(bytes('assets/fonts/Manrope-Variable.ttf'));
  await manrope.load();

  final unbounded = FontLoader('Unbounded')
    ..addFont(bytes('assets/fonts/Unbounded-Variable.ttf'));
  await unbounded.load();
  final icons = FontLoader('MaterialIcons')
    ..addFont(bytes('$materialFonts/MaterialIcons-Regular.otf'));
  await icons.load();

  // Default Material text font, so text without Manrope is not boxes either.
  final roboto = FontLoader('Roboto')
    ..addFont(bytes('$materialFonts/Roboto-Regular.ttf'))
    ..addFont(bytes('$materialFonts/Roboto-Medium.ttf'))
    ..addFont(bytes('$materialFonts/Roboto-Bold.ttf'));
  await roboto.load();

  final emojiPath = shotParam('EMOJI_FONT') ??
      (File(_pcEmojiFont).existsSync() ? _pcEmojiFont : null);
  if (emojiPath != null && File(emojiPath).existsSync()) {
    for (final family in const ['Noto Color Emoji', 'Emoji']) {
      final emoji = FontLoader(family)..addFont(bytes(emojiPath));
      await emoji.load();
    }
  }
}

bool _fontsReady = false;
SeedData? _seed;

/// Fonts and seed are loaded once per test process, outside the fake-async zone.
Future<SeedData> _assets(WidgetTester tester) async {
  if (!_fontsReady) {
    await tester.runAsync(_loadFonts);
    _fontsReady = true;
  }
  _seed ??= (await tester.runAsync(loadShotSeed))!;
  return _seed!;
}

/// Sets the fake device for one picture and restores everything after it.
void setupShotDevice(
  WidgetTester tester, {
  required bool dark,
  required Size size,
  required double textScale,
}) {
  final view = tester.view;
  view.physicalSize = Size(size.width * shotPixelRatio, size.height * shotPixelRatio);
  view.devicePixelRatio = shotPixelRatio;
  view.padding = shotPadding;
  view.viewPadding = shotPadding;
  addTearDown(view.reset);

  tester.platformDispatcher.platformBrightnessTestValue =
      dark ? Brightness.dark : Brightness.light;
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

  if (textScale != 1.0) {
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  }

}

/// Waits until the spinners are gone (async data loaded), then lets the
/// animations finish. Fails with the screen name when a spinner never stops.
Future<void> settleShot(WidgetTester tester, {String screen = ''}) async {
  for (var i = 0; i < 30; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 100)));
    await tester.pump(const Duration(milliseconds: 500));
    if (find.byType(CircularProgressIndicator).evaluate().isEmpty) {
      await tester.pump(const Duration(milliseconds: 500));
      return;
    }
  }
  fail('spinner never stopped on "$screen"');
}

/// Taps the widget with this ValueKey and settles.
Future<void> tapShotKey(WidgetTester tester, String key, {String screen = ''}) async {
  await tester.tap(find.byKey(ValueKey(key)));
  await settleShot(tester, screen: screen);
}

/// Writes the boundary as a PNG: pixels are read on the real engine.
/// [file] is the picture name without .png, e.g. `today_light`.
/// File mode writes SHOTS_OUT/file.png; print mode prints the PNG as base64 lines.
Future<void> _writeShot(WidgetTester tester, GlobalKey key, String file) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(find.byKey(key));
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: shotPixelRatio);
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  if (shotStdout) {
    final text = base64Encode(bytes!);
    for (var i = 0; i < text.length; i += 2000) {
      final end = i + 2000 < text.length ? i + 2000 : text.length;
      // ignore: avoid_print
      print('PNG:$file.png:${text.substring(i, end)}');
    }
    return;
  }
  final out = shotParam('SHOTS_OUT')!;
  Directory(out).createSync(recursive: true);
  File('$out/$file.png').writeAsBytesSync(bytes!);
}

/// Base overrides are replaced by user overrides for the same provider.
List<Override> _merge(List<Override> base, List<Override> user) {
  // ignore: invalid_use_of_visible_for_testing_member
  final own = {for (final o in user) o.origin};
  return [
    // ignore: invalid_use_of_visible_for_testing_member
    for (final o in base) if (!own.contains(o.origin)) o,
    ...user,
  ];
}

bool _matches(String name, String? only) {
  if (only == null) return true;
  return name == only || name.startsWith('${only}_');
}

/// The picture filter: shotFilter (run file) first, then SHOTS_SCREEN.
String? _onlyFilter() {
  final fromRun = shotFilter;
  if (fromRun != null && fromRun.isNotEmpty) return fromRun;
  return shotParam('SHOTS_SCREEN');
}

/// Registers one picture: `name_light.png` and `name_dark.png`.
///
/// [route] opens a path in the real app (ShotApp, the same shell as OrarioApp). [home]
/// shows a widget in a plain MaterialApp with AppTheme and locale uk instead; the two
/// are exclusive. [overrides] are added to the base ones (app config, fixed date, seed,
/// no consent gate); a user override for the same provider replaces the base one.
/// [prefs] are the SharedPreferences values; otherwise the filled demo household,
/// or nothing when [empty] is true. [withoutPlan] drops the meal plan of the prefs
/// (the auto plan needs free slots). [textScale] sets the system text scale.
/// [prepare] runs after the route is open, before the picture is written; after it the
/// open route must still be [route], or the picture fails with its name.
void screenShot(
  String name, {
  String? route,
  /// The path expected after [prepare]; null means [route] itself.
  String? landing,
  Widget Function()? home,
  List<Override> overrides = const [],
  Map<String, Object>? prefs,
  bool empty = false,
  bool withoutPlan = false,
  double textScale = 1.0,
  Size size = const Size(412, 915),
  Future<void> Function(WidgetTester tester, ProviderContainer container)? prepare,
  SeedData Function(SeedData seed)? seedChange,
}) {
  final index = _registered++;
  if (route != null && home != null) {
    throw ArgumentError('screenShot "$name": route and home are exclusive');
  }
  if (!_matches(name, _onlyFilter())) return;
  if (shotShards > 1 && index % shotShards != shotShard) return;
  final skip = !shotStdout && shotParam('SHOTS_OUT') == null;

  for (final dark in const [false, true]) {
    final file = '${name}_${dark ? 'dark' : 'light'}';
    testWidgets(file, (tester) async {
      // Shadows are drawn for real here (flutter_test turns them off by default).
      // The old value comes back in finally: flutter_test checks it after the test body.
      final previousShadows = debugDisableShadows;
      debugDisableShadows = false;
      try {
        final base = await _assets(tester);
        final seed = seedChange == null ? base : seedChange(base);
        setupShotDevice(tester, dark: dark, size: size, textScale: textScale);
        final Map<String, Object> shotValues =
            prefs ?? (empty ? const <String, Object>{} : shotPrefs(seed, full: true));
        SharedPreferences.setMockInitialValues(
          withoutPlan ? (Map<String, Object>.of(shotValues)..remove('meal_plan_v1')) : shotValues,
        );

        final container = ProviderContainer(overrides: _merge([
          ...baseShotOverrides(seed),
          consentRequiredProvider.overrideWithValue(false),
        ], overrides));
        addTearDown(container.dispose);

        final boundaryKey = GlobalKey(debugLabel: 'shot-boundary');
        final Widget app = home == null
            ? const ShotApp()
            : MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: _shotTheme(AppTheme.light()),
                darkTheme: _shotTheme(AppTheme.dark()),
                themeMode: ThemeMode.system,
                locale: const Locale('uk'),
                supportedLocales: const [Locale('uk')],
                localizationsDelegates: const [
                  GlobalMaterialLocalizations.delegate,
                  GlobalWidgetsLocalizations.delegate,
                  GlobalCupertinoLocalizations.delegate,
                ],
                home: home(),
              );
        await tester.pumpWidget(UncontrolledProviderScope(
          container: container,
          child: RepaintBoundary(key: boundaryKey, child: app),
        ));
        await settleShot(tester, screen: name);

        if (route != null) {
          container.read(routerProvider).go(route);
          await settleShot(tester, screen: name);
        }
        if (prepare != null) {
          await prepare(tester, container);
          await settleShot(tester, screen: name);
        }
        if (route != null) {
          final opened = container.read(routerProvider).routerDelegate.currentConfiguration.uri.path;
          final wanted = (landing ?? route).split('?').first;
          if (opened != wanted) {
            fail('shot "$file": open route is "$opened", expected "$wanted" (a tap hit another screen?)');
          }
        }

        await _writeShot(tester, boundaryKey, file);
      } finally {
        debugDisableShadows = previousShadows;
      }
    }, skip: skip, timeout: const Timeout(Duration(minutes: 1)));
  }
}
