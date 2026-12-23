import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/app.dart';
import 'dart:typed_data';

import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/platform/image_sharer.dart';
import 'package:my_app/core/l10n/s_s4.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/shopping/data/text_sharer.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSharer implements TextSharer {
  final shared = <String>[];
  bool opened = true;

  @override
  Future<bool> share(String text) async {
    shared.add(text);
    return opened;
  }
}

/// A picture channel is there (Android); the picture itself is not used by this test.
class _FakePictures implements ImageSharer {
  @override
  Future<bool> share(Uint8List png, {required String name, String? text}) async => true;

  @override
  Future<bool> save(Uint8List png, {required String name}) async => true;
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('a recipe is shared as text with ingredients and steps', (tester) async {
    SharedPreferences.setMockInitialValues({
      'family_v1': encodeFamily([
        FamilyMember.of('a', MemberType.adult, name: 'Олена'),
        FamilyMember.of('b', MemberType.adult, name: 'Андрій'),
      ]),
    });
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final sharer = _FakeSharer();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        textSharerProvider.overrideWithValue(sharer),
        // The menu with the text and the picture item is shown only with a picture channel.
        imageSharerProvider.overrideWithValue(_FakePictures()),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/recipes/borscht');
    await _settle(tester);

    await tester.tap(find.byKey(const ValueKey('share_recipe')));
    await _settle(tester);
    await tester.tap(find.text(SS4.shareAsText));
    await _settle(tester);
    expect(sharer.shared.length, 1);
    final text = sharer.shared.single;
    expect(text, contains('Інгредієнти:\n• '));
    expect(text, contains('Приготування:\n1. '));
    expect(text, matches(RegExp(r'\d+ порці\S+ · ')));
    // Two adults on the screen: 2 portions (soup group, 100% each), recipe.servings is 4.
    expect(text, contains('2 порції · '));
    expect(find.text(S.recipeShareCopied), findsNothing);

    sharer.opened = false;
    await tester.tap(find.byKey(const ValueKey('share_recipe')));
    await _settle(tester);
    await tester.tap(find.text(SS4.shareAsText));
    await _settle(tester);
    expect(find.text(S.recipeShareCopied), findsOneWidget);
  });
}
