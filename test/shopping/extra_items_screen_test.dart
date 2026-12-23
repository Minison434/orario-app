import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/core/l10n/s_s6.dart';
import 'package:my_app/core/l10n/strings.dart';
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
  testWidgets('hand-added items work without a plan: add, tick, share, remove', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.binding.setSurfaceSize(const Size(420, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final sharer = _FakeSharer();

    await tester.pumpWidget(ProviderScope(
      overrides: [
        appConfigProvider.overrideWithValue(const AppConfig(flavor: Flavor.dev)),
        textSharerProvider.overrideWithValue(sharer),
      ],
      child: const OrarioApp(),
    ));
    await _settle(tester);

    // No plan: the empty message, and the quick field to start a list by hand.
    await tester.tap(find.text(S.shopping).last);
    await _settle(tester);
    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(SS6.planEmptyTitle), findsOneWidget);
    expect(find.text(S.goToPlan), findsOneWidget);
    expect(find.byKey(const ValueKey('quick_add')), findsOneWidget);
    expect(find.byKey(const ValueKey('share_list')), findsNothing);

    // The "+" of the quick field adds; a message confirms it.
    await tester.enterText(find.byKey(const ValueKey('quick_add')), '  Хліб   білий ');
    await tester.tap(find.byKey(const ValueKey('extra_add_top')));
    await _settle(tester);
    expect(find.text('Хліб білий'), findsOneWidget);
    expect(find.text(SS6.added(1)), findsOneWidget);
    // With a hand-made list the plan hint shrinks to a small card.
    expect(find.text(S.extrasTitle), findsOneWidget);
    expect(find.text(SS6.planEmptyTitle), findsOneWidget);
    expect(find.byKey(const ValueKey('no_plan')), findsWidgets);
    expect(find.byType(EmptyState), findsNothing);

    // A second thing, to remove it again.
    await tester.enterText(find.byKey(const ValueKey('quick_add')), 'Мило');
    await tester.tap(find.byKey(const ValueKey('extra_add_top')));
    await _settle(tester);
    expect(find.text('Мило'), findsOneWidget);
    await tester.tap(find.byTooltip(S.extrasDelete).last);
    await _settle(tester);
    expect(find.text('Мило'), findsNothing);

    // Now there is something to share, and it is in the text.
    await tester.tap(find.byKey(const ValueKey('share_list')));
    await _settle(tester);
    expect(sharer.shared.single, contains('${S.extrasTitle}\n• Хліб білий'));

    // Ticked off: it leaves the text, and with nothing left the person is told.
    await tester.tap(find.text('Хліб білий'));
    await _settle(tester);
    await tester.tap(find.byKey(const ValueKey('share_list')));
    await _settle(tester);
    expect(sharer.shared.length, 1);
    expect(find.text(S.shoppingShareNothing), findsOneWidget);

    // Remove: the bought thing is in the folded block; the list is empty again.
    expect(find.text(SS6.allBought), findsOneWidget);
    expect(find.text('Хліб білий'), findsNothing);
    await tester.tap(find.byKey(const ValueKey('bought_block')));
    await _settle(tester);
    expect(find.text('Хліб білий'), findsOneWidget);
    expect(find.text(S.extrasClearBought), findsOneWidget);
    await tester.tap(find.byTooltip(S.extrasDelete));
    await _settle(tester);
    expect(find.text('Хліб білий'), findsNothing);
    expect(find.byKey(const ValueKey('share_list')), findsNothing);
  });
}
