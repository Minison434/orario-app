import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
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

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('the shopping list is shared as text; with the clipboard a hint is shown', (tester) async {
    SharedPreferences.setMockInitialValues({
      'meal_plan_v1': '[{"date":"2026-10-14","meal":"breakfast","recipe":"oatmeal_apple","portions":2}]',
    });
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final sharer = _FakeSharer();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        todayProvider.overrideWithValue(DateTime.utc(2026, 10, 14)),
        textSharerProvider.overrideWithValue(sharer),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    await tester.tap(find.text(S.shopping).last);
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('share_list')));
    await _settle(tester);

    expect(sharer.shared.length, 1);
    final text = sharer.shared.single;
    expect(text, startsWith('Список покупок · '));
    expect(text, contains('• '));
    expect(text, contains('Разом: '));
    // The system sheet opened, so no clipboard hint.
    expect(find.text(S.shoppingShareCopied), findsNothing);

    // On a device without a Share sheet the text is copied and the person is told.
    sharer.opened = false;
    await tester.tap(find.byKey(const ValueKey('share_list')));
    await _settle(tester);
    expect(sharer.shared.length, 2);
    expect(find.text(S.shoppingShareCopied), findsOneWidget);
  });
}
