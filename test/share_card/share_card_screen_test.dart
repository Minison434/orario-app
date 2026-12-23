import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s11.dart';
import 'package:my_app/core/platform/image_sharer.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/recipes/data/seed_repository.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/recipes/domain/recipe.dart';
import 'package:my_app/features/recipes/presentation/cover/dish_cover.dart';
import 'package:my_app/features/share_card/data/share_card_providers.dart';
import 'package:my_app/features/share_card/presentation/share_card_screen.dart';
import 'package:my_app/features/share_card/presentation/share_card_view.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../screens/shot_data.dart';

/// A 1x1 PNG, enough for a photo of one's own.
const _pixel = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhWpD'
    'xwAAAABJRU5ErkJggg==';

class _Sharer implements ImageSharer {
  _Sharer({this.result = true});

  final bool result;
  final calls = <({String method, Uint8List png, String name, String? text})>[];

  @override
  Future<bool> share(Uint8List png, {required String name, String? text}) async {
    calls.add((method: 'share', png: png, name: name, text: text));
    return result;
  }

  @override
  Future<bool> save(Uint8List png, {required String name}) async {
    calls.add((method: 'save', png: png, name: name, text: null));
    return result;
  }
}

late SeedData _seed;

SeedData _with(Recipe recipe, {bool prices = true, List<Ingredient> extra = const []}) => SeedData(
      ingredients: {..._seed.ingredients, for (final i in extra) i.id: i},
      recipes: [recipe],
      prices: prices ? _seed.prices : const [],
    );

Recipe _copy({
  String? title,
  int? minutes,
  List<RecipeIngredient>? ingredients,
  String? imageAsset,
  String? photoPath,
  bool isOwn = false,
}) {
  final base = _seed.recipesById['borscht']!;
  return Recipe(
    id: base.id,
    title: title ?? base.title,
    servings: base.servings,
    minutes: minutes ?? base.minutes,
    ingredients: ingredients ?? base.ingredients,
    steps: base.steps,
    imageAsset: imageAsset,
    photoPath: photoPath,
    isOwn: isOwn,
  );
}

Override _data(SeedData data) => seedDataProvider.overrideWith((ref) => data);

void _device(WidgetTester tester, {double width = 412, double textScale = 1, bool dark = false}) {
  tester.view.physicalSize = Size(width, 915);
  tester.view.devicePixelRatio = 1;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  tester.platformDispatcher.platformBrightnessTestValue = dark ? Brightness.dark : Brightness.light;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
  addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
}

Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _pump(
  WidgetTester tester, {
  _Sharer? sharer,
  String id = 'borscht',
  bool canSave = true,
  List<Override> overrides = const [],
  bool settle = true,
}) async {
  SharedPreferences.setMockInitialValues({});
  await tester.pumpWidget(ProviderScope(
    key: UniqueKey(),
    retry: (_, _) => null,
    overrides: [
      ...baseShotOverrides(_seed),
      imageSharerProvider.overrideWithValue(sharer ?? _Sharer()),
      canSaveImageProvider.overrideWith((ref) => canSave),
      ...overrides,
    ],
    child: MaterialApp(
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: ShareCardScreen(recipeId: id),
    ),
  ));
  if (settle) await _settle(tester);
}

/// Taps an action and waits for the real image encoding.
Future<void> _export(WidgetTester tester, _Sharer sharer, String label) async {
  final before = sharer.calls.length;
  await tester.tap(find.text(label));
  for (var i = 0; i < 100 && sharer.calls.length == before; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
    await tester.pump();
  }
  expect(sharer.calls.length, before + 1);
  await tester.pump(const Duration(milliseconds: 750));
}

/// Width and height from the PNG header.
(int, int) _pngSize(Uint8List png) {
  final header = ByteData.sublistView(png, 16, 24);
  return (header.getUint32(0), header.getUint32(4));
}

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    for (final (family, file) in const [
      ('Manrope', 'assets/fonts/Manrope-Variable.ttf'),
      ('Unbounded', 'assets/fonts/Unbounded-Variable.ttf'),
    ]) {
      final bytes = await File(file).readAsBytes();
      await (FontLoader(family)..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    }
    _seed = await loadShotSeed();
  });

  testWidgets('exports the exact sizes and sends no text', (tester) async {
    _device(tester);
    final sharer = _Sharer();
    await _pump(tester, sharer: sharer);

    await _export(tester, sharer, SS11.share);
    expect(_pngSize(sharer.calls.last.png), (1080, 1350));
    expect(sharer.calls.last.name, 'orario_borscht_feed');
    expect(sharer.calls.last.text, isNull);
    expect(find.byType(SnackBar), findsNothing);

    await tester.tap(find.byKey(const ValueKey('share_card_story')));
    await tester.pump();
    await _export(tester, sharer, SS11.save);
    expect(sharer.calls.last.method, 'save');
    expect(_pngSize(sharer.calls.last.png), (1080, 1920));
    expect(sharer.calls.last.name, 'orario_borscht_story');
    expect(find.text(SS11.saved), findsOneWidget);
  });

  testWidgets('the picture does not depend on the phone settings', (tester) async {
    final sharer = _Sharer();
    _device(tester);
    await _pump(tester, sharer: sharer);
    await _export(tester, sharer, SS11.share);

    _device(tester, width: 320, textScale: 2, dark: true);
    await _pump(tester, sharer: sharer);
    await tester.ensureVisible(find.byType(ShareCardView));
    await _export(tester, sharer, SS11.share);

    expect(tester.takeException(), isNull);
    expect(listEquals(sharer.calls.first.png, sharer.calls.last.png), isTrue);
  });

  testWidgets('without a price the switch is off and inactive', (tester) async {
    _device(tester);
    await _pump(tester, overrides: [_data(_with(_copy(), prices: false))]);
    final tile = tester.widget<SwitchListTile>(find.byType(SwitchListTile));
    expect(tile.value, isFalse);
    expect(tile.onChanged, isNull);
    expect(find.text(SS11.noPrice), findsOneWidget);
    expect(find.textContaining('за порцію'), findsNothing);
  });

  testWidgets('a long name and many products fit both formats', (tester) async {
    final extra = [
      for (var i = 0; i < 18; i++)
        Ingredient(id: 'x$i', name: 'Дуже довга назва продукту номер $i', aisle: Aisle.grocery),
    ];
    final recipe = _copy(
      title: 'Дуже довга назва страви з печеними овочами, вершковим соусом, '
          'ароматними травами та часниковими грінками по-домашньому',
      minutes: 0,
      ingredients: [
        for (final i in extra) RecipeIngredient(ingredientId: i.id, quantity: Quantity.of(100, Unit.g)),
      ],
    );
    _device(tester, width: 320, textScale: 2);
    await _pump(tester, overrides: [_data(_with(recipe, extra: extra))]);
    expect(find.text(SS11.more(12)), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(DishCover)).height,
        moreOrLessEquals(ShareCardFormat.feed.height * 0.55, epsilon: 0.01));

    await tester.ensureVisible(find.byKey(const ValueKey('share_card_story')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('share_card_story')));
    await _settle(tester);
    expect(tester.getSize(find.byType(ShareCardView)), ShareCardFormat.story.size);
    expect(find.text(SS11.more(12)), findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(DishCover)).height,
        moreOrLessEquals(ShareCardFormat.story.height * 0.55, epsilon: 0.01));
  });

  testWidgets('a long name, a price and many products fit both formats', (tester) async {
    final extra = [
      for (var i = 0; i < 18; i++)
        Ingredient(id: 'x$i', name: 'Дуже довга назва продукту номер $i', aisle: Aisle.grocery),
    ];
    final recipe = _copy(
      title: 'Наваристий український борщ з квасолею, копченими реберцями та пампушками з часником',
      ingredients: [
        ..._seed.recipesById['borscht']!.ingredients,
        for (final i in extra) RecipeIngredient(ingredientId: i.id, quantity: Quantity.of(100, Unit.g)),
      ],
    );
    _device(tester);
    await _pump(tester, overrides: [_data(_with(recipe, extra: extra))]);
    expect(find.textContaining('за порцію'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.byKey(const ValueKey('share_card_story')));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('share_card_story')));
    await _settle(tester);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a bundled photo is not used', (tester) async {
    _device(tester);
    await _pump(tester, overrides: [_data(_with(_copy(imageAsset: 'assets/images/borscht.webp')))]);
    final card = find.byType(ShareCardView);
    expect(find.descendant(of: card, matching: find.byType(Image)), findsNothing);
    expect(find.descendant(of: card, matching: find.byType(DishCover)), findsOneWidget);
  });

  testWidgets('the own photo of an own recipe is used', (tester) async {
    final dir = Directory.systemTemp.createTempSync('share_card');
    addTearDown(() => dir.deleteSync(recursive: true));
    final file = File('${dir.path}/photo.png')..writeAsBytesSync(base64Decode(_pixel));
    final sharer = _Sharer();

    _device(tester);
    await _pump(tester,
        sharer: sharer, overrides: [_data(_with(_copy(isOwn: true, photoPath: file.path)))]);
    final card = find.byType(ShareCardView);
    expect(find.descendant(of: card, matching: find.byType(Image)), findsOneWidget);
    await _export(tester, sharer, SS11.share);
    expect(_pngSize(sharer.calls.last.png), (1080, 1350));
  });

  testWidgets('a failed share or save says so', (tester) async {
    _device(tester);
    final sharer = _Sharer(result: false);
    await _pump(tester, sharer: sharer);
    await _export(tester, sharer, SS11.share);
    expect(find.text(SS11.notShared), findsOneWidget);

    ScaffoldMessenger.of(tester.element(find.byType(ShareCardView))).removeCurrentSnackBar();
    await tester.pump();
    await _export(tester, sharer, SS11.save);
    expect(find.text(SS11.notSaved), findsOneWidget);
  });

  testWidgets('no save button when the phone cannot save', (tester) async {
    _device(tester);
    await _pump(tester, canSave: false);
    expect(find.text(SS11.share), findsOneWidget);
    expect(find.text(SS11.save), findsNothing);
  });

  testWidgets('loading shows a skeleton and no actions', (tester) async {
    _device(tester);
    await _pump(tester,
        settle: false,
        overrides: [seedDataProvider.overrideWith((ref) => Completer<SeedData>().future)]);
    await tester.pump();
    expect(find.byType(Skeleton), findsOneWidget);
    expect(find.byType(ActionBar), findsNothing);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('an error offers a retry', (tester) async {
    var loads = 0;
    _device(tester);
    await _pump(tester, overrides: [
      seedDataProvider.overrideWith((ref) async {
        loads++;
        throw StateError('broken');
      }),
    ]);
    expect(find.byType(ErrorState), findsOneWidget);
    await tester.tap(find.text(SCommon.retry));
    await _settle(tester);
    expect(loads, 2);
  });

  testWidgets('an unknown recipe is reported', (tester) async {
    _device(tester);
    await _pump(tester, id: 'nope');
    expect(find.text(SS11.notFound), findsOneWidget);
    expect(find.byType(ActionBar), findsNothing);
  });

  test('canSave follows the native side', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    const channel = MethodChannel('orario/image');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    addTearDown(() => debugDefaultTargetPlatformOverride = null);

    Future<bool> read() {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      return container.read(canSaveImageProvider.future);
    }

    expect(await read(), isTrue, reason: 'no native method yet');
    messenger.setMockMethodCallHandler(channel, (call) async => false);
    expect(await read(), isFalse);
    messenger.setMockMethodCallHandler(channel, (call) async => null);
    expect(await read(), isFalse);
    messenger.setMockMethodCallHandler(channel, (call) async => throw PlatformException(code: 'x'));
    expect(await read(), isFalse);
    messenger.setMockMethodCallHandler(channel, (call) async => true);
    expect(await read(), isTrue);
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await read(), isFalse);
  });
}
