import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<void> _settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

const _text = '''
Млинці на молоці

Інгредієнти:
- 300 г борошна
- 500 мл молока
- 2 яйця
- 100 г топінамбура
- сіль за смаком

Приготування:
1. Змішайте борошно з молоком і яйцями.
2. Смажте по 2 хвилини з кожного боку.
''';

void main() {
  // Single widget test per file: asset loading works in the first test only.
  testWidgets('a recipe pasted as text fills the form', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(420, 2200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev))],
      child: const OrarioApp(),
    ));
    await _settle(tester);
    await tester.tap(find.text(S.recipes).last);
    await _settle(tester);
    await tester.tap(find.byTooltip(S.ownAdd));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('choose_manual')));
    await _settle(tester);

    // Nothing readable: a message, the form stays empty.
    await tester.tap(find.byKey(const ValueKey('paste_text')));
    await _settle(tester);
    await tester.enterText(find.byKey(const ValueKey('paste_field')), 'Інгредієнти:');
    await tester.tap(find.byKey(const ValueKey('paste_confirm')));
    await _settle(tester);
    expect(find.text(S.pasteNothing), findsOneWidget);

    // A real recipe: title, 4 ingredients (3 from the catalog, 1 of one's own), 2 steps, 1 line left over.
    await tester.tap(find.byKey(const ValueKey('paste_text')));
    await _settle(tester);
    await tester.enterText(find.byKey(const ValueKey('paste_field')), _text);
    await tester.tap(find.byKey(const ValueKey('paste_confirm')));
    await _settle(tester);

    expect(find.text(S.pasteNothing), findsNothing);
    expect(find.text(S.pasteDone(4, 2, 1)), findsOneWidget);
    expect(find.widgetWithText(TextField, 'Млинці на молоці'), findsOneWidget);
    expect(find.text('Борошно'), findsOneWidget);
    expect(find.text('Молоко'), findsOneWidget);
    expect(find.text('Яйця'), findsOneWidget);
    // The topinambur is not in the catalog: it is kept as a product of one's own.
    expect(find.text('топінамбура'), findsOneWidget);
    expect(find.text('Змішайте борошно з молоком і яйцями.'), findsOneWidget);
    expect(find.text('Смажте по 2 хвилини з кожного боку.'), findsOneWidget);
  });
}
