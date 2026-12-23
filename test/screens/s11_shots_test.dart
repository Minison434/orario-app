// Pictures of the "recipe picture" screen and the ready pictures themselves.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s11.dart';
import 'package:my_app/core/platform/image_sharer.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/share_card/data/share_card_providers.dart';
import 'package:my_app/features/share_card/presentation/share_card_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'shot_data.dart';
import 'shot_kit.dart';

class _Keep implements ImageSharer {
  Uint8List? png;

  @override
  Future<bool> share(Uint8List bytes, {required String name, String? text}) async {
    png = bytes;
    return true;
  }

  @override
  Future<bool> save(Uint8List bytes, {required String name}) async => true;
}

/// Borscht with a very long name and the products of two dishes.
Future<SeedData> _long(Ref ref) async {
  final base = await ref.watch(baseSeedProvider.future);
  final borscht = base.recipesById['borscht']!;
  final burrito = base.recipesById['burrito_beef_beans']!;
  final recipe = Recipe(
    id: borscht.id,
    title: 'Наваристий український борщ з квасолею, копченими реберцями та пампушками з часником',
    servings: borscht.servings,
    minutes: borscht.minutes,
    ingredients: [...borscht.ingredients, ...burrito.ingredients],
    steps: borscht.steps,
  );
  return SeedData(ingredients: base.ingredients, recipes: [recipe], prices: base.prices);
}

Future<void> _story(WidgetTester tester, ProviderContainer _) =>
    tapShotKey(tester, 'share_card_story', screen: 's11');

/// Saves the exported picture of [id] as `<name>.png`. The fonts are loaded by
/// shot_kit for the screen pictures registered above, so these run after them.
void _ready(String name, String id, {required bool story}) {
  final only = shotFilter ?? shotParam('SHOTS_SCREEN');
  if (only != null && only.isNotEmpty && !name.startsWith(only)) return;
  // The whole set is split between run files: take these in one of them only.
  if (shotShard != 0) return;

  testWidgets(name, (tester) async {
    final previousShadows = debugDisableShadows;
    debugDisableShadows = false;
    try {
      final seed = (await tester.runAsync(loadShotSeed))!;
      setupShotDevice(tester, dark: false, size: const Size(412, 915), textScale: 1);
      SharedPreferences.setMockInitialValues(const {});
      final sharer = _Keep();
      await tester.pumpWidget(ProviderScope(
        overrides: [
          ...baseShotOverrides(seed),
          imageSharerProvider.overrideWithValue(sharer),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: ShareCardScreen(recipeId: id)),
      ));
      await settleShot(tester, screen: name);
      if (story) await tapShotKey(tester, 'share_card_story', screen: name);

      await tester.tap(find.text(SS11.share));
      for (var i = 0; i < 100 && sharer.png == null; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
        await tester.pump();
      }
      _write(name, sharer.png!);
    } finally {
      debugDisableShadows = previousShadows;
    }
  }, skip: !shotStdout && shotParam('SHOTS_OUT') == null);
}

/// The same two ways out as in shot_kit: lines in the output on the PC, a file here.
void _write(String name, Uint8List png) {
  if (shotStdout) {
    final text = base64Encode(png);
    for (var i = 0; i < text.length; i += 2000) {
      // ignore: avoid_print
      print('PNG:$name.png:${text.substring(i, math.min(i + 2000, text.length))}');
    }
    return;
  }
  final out = shotParam('SHOTS_OUT')!;
  Directory(out).createSync(recursive: true);
  File('$out/$name.png').writeAsBytesSync(png);
}

void main() {
  const route = '/share-card/borscht';
  // As on Android: without it the frame depends on when the channel answers.
  final canSave = canSaveImageProvider.overrideWith((ref) => true);
  screenShot('s11_feed', route: route, overrides: [canSave]);
  screenShot('s11_story', route: route, overrides: [canSave], prepare: _story);
  screenShot(
    's11_noprice',
    route: route,
    overrides: [
      canSave,
      seedDataProvider.overrideWith((ref) async {
        final base = await ref.watch(baseSeedProvider.future);
        return SeedData(ingredients: base.ingredients, recipes: base.recipes, prices: const []);
      }),
    ],
  );
  screenShot('s11_long', route: route, overrides: [canSave, seedDataProvider.overrideWith(_long)]);
  screenShot('s11_large', route: route, overrides: [canSave], textScale: 1.3);

  _ready('s11_ready_borscht_4x5', 'borscht', story: false);
  _ready('s11_ready_borscht_9x16', 'borscht', story: true);
  _ready('s11_ready_long_4x5', 'burrito_beef_beans', story: false);
  _ready('s11_ready_long_9x16', 'burrito_beef_beans', story: true);
}
