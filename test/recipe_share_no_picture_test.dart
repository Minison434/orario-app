import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/s_s4.dart';
import 'package:my_app/features/family/domain/family.dart';
import 'package:my_app/features/shopping/data/text_sharer.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSharer implements TextSharer {
  final shared = <String>[];

  @override
  Future<bool> share(String text) async {
    shared.add(text);
    return true;
  }
}

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('without a picture channel the share button shares the text at once', (tester) async {
    SharedPreferences.setMockInitialValues({
      'family_v1': encodeFamily([
        FamilyMember.of('a', MemberType.adult, name: 'Олена'),
      ]),
    });
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final sharer = _FakeSharer();

    // No imageSharerProvider override: on Linux it is NoImageSharer.
    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        textSharerProvider.overrideWithValue(sharer),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);
    GoRouter.of(tester.element(find.byType(Scaffold).first)).push('/recipes/borscht');
    await _settle(tester);

    expect(find.byWidgetPredicate((w) => w is PopupMenuButton<bool>), findsNothing);
    expect(find.text(SS4.shareAsPicture), findsNothing);
    await tester.tap(find.byKey(const ValueKey('share_recipe')));
    await _settle(tester);
    expect(find.text(SS4.shareAsPicture), findsNothing);
    expect(sharer.shared.length, 1);
    expect(sharer.shared.single, contains('Інгредієнти:\n• '));
  });
}
