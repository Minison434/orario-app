import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s4.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';

import 'helpers.dart';

void main() {
  group('Meter', () {
    test('tones change at 85% and above the limit', () {
      expect(Meter.toneFor(0, 100), MeterTone.normal);
      expect(Meter.toneFor(84, 100), MeterTone.normal);
      expect(Meter.toneFor(85, 100), MeterTone.near);
      expect(Meter.toneFor(100, 100), MeterTone.near);
      expect(Meter.toneFor(101, 100), MeterTone.over);
      expect(Meter.toneFor(0, 0), MeterTone.normal);
      expect(Meter.toneFor(1, 0), MeterTone.over);
      expect(Meter.toneFor(1, -5), MeterTone.over);
    });

    testWidgets('says by how much the limit is exceeded', (tester) async {
      await tester.pumpWidget(host(const Meter(value: 112, max: 100, label: '112 з 100')));
      expect(find.text('112 з 100'), findsOneWidget);
      expect(find.text('понад бюджет на 12'), findsOneWidget);
    });

    testWidgets('a custom text for the excess, and a zero limit', (tester) async {
      await tester.pumpWidget(host(Column(children: [
        Meter(value: 5, max: 0, label: '5 з 0', overLabel: (o) => 'понад бюджет на $o грн'),
        const Meter(value: 0, max: 0, label: '0 з 0'),
      ])));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('понад бюджет на 5 грн'), findsOneWidget);
    });
  });

  group('MoneyText', () {
    testWidgets('shows the sum, "від" and tabular figures', (tester) async {
      await tester.pumpWidget(host(const MoneyText(Money.uah(39, 90), approximate: true)));
      final text = tester.widget<Text>(find.text(SS4.atLeast('39,90 грн')));
      expect(text.style?.fontFeatures, contains(const FontFeature.tabularFigures()));
    });

    testWidgets('without a price says so in the second colour', (tester) async {
      await tester.pumpWidget(host(const MoneyText(null, size: MoneySize.hero)));
      final text = tester.widget<Text>(find.text('ціни немає'));
      expect(text.style?.color, AppTheme.light().colorScheme.onSurfaceVariant);
    });
  });

  group('PriceTag', () {
    testWidgets('reads as one phrase', (tester) async {
      final handle = tester.ensureSemantics();
      await tester.pumpWidget(host(const Column(children: [
        PriceTag(Money.uah(39, 90), kind: PriceTagKind.best),
        PriceTag(Money.uah(12), kind: PriceTagKind.muted),
        PriceTag.text('економія 42 грн'),
      ])));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Ціна 39,90 грн, найвигідніше'), findsOneWidget);
      expect(find.bySemanticsLabel('Ціна 12,00 грн, демо-ціна'), findsOneWidget);
      expect(find.bySemanticsLabel('економія 42 грн'), findsOneWidget);
      expect(find.text('найвигідніше'), findsOneWidget);
      handle.dispose();
    });

    testWidgets('grows in, and is still when animations are removed', (tester) async {
      Finder grow(Finder of) =>
          find.descendant(of: of, matching: find.byType(TweenAnimationBuilder<double>));
      await tester.pumpWidget(host(const PriceTag(Money.uah(1))));
      expect(grow(find.byType(PriceTag)), findsOneWidget);
      await tester.pumpWidget(host(const PriceTag(Money.uah(1)), disableAnimations: true));
      await tester.pump();
      expect(grow(find.byType(PriceTag)), findsNothing);
    });
  });

  group('AsyncBody', () {
    Widget body(AsyncValue<List<String>> value, {VoidCallback? onRetry}) => host(
          AsyncBody<List<String>>(
            value: value,
            isEmpty: (v) => v.isEmpty,
            onRetry: onRetry,
            data: (v) => Text(v.join()),
          ),
          scroll: false,
        );

    testWidgets('loading shows a skeleton', (tester) async {
      await tester.pumpWidget(body(const AsyncLoading()));
      expect(find.byType(SkeletonList), findsOneWidget);
    });

    testWidgets('error shows a human phrase and retries', (tester) async {
      var retries = 0;
      await tester.pumpWidget(body(
        AsyncError(Exception('secret 500'), StackTrace.empty),
        onRetry: () => retries++,
      ));
      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.textContaining('secret'), findsNothing);
      await tester.tap(find.text('Спробувати ще'));
      expect(retries, 1);
    });

    testWidgets('empty shows the empty state', (tester) async {
      await tester.pumpWidget(body(const AsyncData([])));
      expect(find.byType(EmptyState), findsOneWidget);
    });

    testWidgets('data is shown', (tester) async {
      await tester.pumpWidget(body(const AsyncData(['борщ'])));
      expect(find.text('борщ'), findsOneWidget);
    });
  });

  group('QtyStepper', () {
    Widget stepper(int value, ValueChanged<int> onChanged) =>
        host(Center(child: QtyStepper(value: value, onChanged: onChanged, min: 1, max: 3)));

    IconButton button(WidgetTester tester, IconData icon) =>
        tester.widget<IconButton>(find.widgetWithIcon(IconButton, icon));

    testWidgets('buttons are disabled at the limits', (tester) async {
      await tester.pumpWidget(stepper(1, (_) {}));
      expect(button(tester, Icons.remove_rounded).onPressed, isNull);
      expect(button(tester, Icons.add_rounded).onPressed, isNotNull);
      await tester.pumpWidget(stepper(3, (_) {}));
      expect(button(tester, Icons.remove_rounded).onPressed, isNotNull);
      expect(button(tester, Icons.add_rounded).onPressed, isNull);
    });

    testWidgets('steps by one with 48 dp targets', (tester) async {
      final got = <int>[];
      await tester.pumpWidget(stepper(2, got.add));
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.tap(find.byIcon(Icons.remove_rounded));
      expect(got, [3, 1]);
      final size = tester.getSize(find.widgetWithIcon(IconButton, Icons.add_rounded));
      expect(size.width, greaterThanOrEqualTo(48));
      expect(size.height, greaterThanOrEqualTo(48));
    });
  });

  testWidgets('ReceiptCard folds to one line and opens again', (tester) async {
    await tester.pumpWidget(host(const ReceiptCard(
      title: 'Підсумки',
      lines: [ReceiptLine('Страви', '18')],
      total: ReceiptLine('Разом', '100 грн'),
      collapsible: true,
    )));
    expect(find.text('Страви'), findsOneWidget);
    await tester.tap(find.text('Підсумки'));
    await tester.pumpAndSettle();
    expect(find.text('Страви'), findsNothing);
    expect(find.text('100 грн'), findsOneWidget);
    await tester.tap(find.text('Підсумки'));
    await tester.pumpAndSettle();
    expect(find.text('Страви'), findsOneWidget);
  });

  testWidgets('an open ReceiptCard whose total repeats the title still has a header', (tester) async {
    await tester.pumpWidget(host(const ReceiptCard(
      title: 'Залишок',
      lines: [ReceiptLine('Купити', '18')],
      total: ReceiptLine('Залишок', '100 грн'),
      collapsible: true,
    )));
    expect(find.text('Розрахунок'), findsOneWidget);
    expect(find.text('Залишок'), findsOneWidget);
    await tester.tap(find.text('Розрахунок'));
    await tester.pumpAndSettle();
    expect(find.text('Розрахунок'), findsNothing);
    expect(find.text('Залишок'), findsOneWidget);
  });

  testWidgets('Skeleton is still when animations are removed', (tester) async {
    await tester.pumpWidget(host(const Skeleton(), disableAnimations: true));
    await tester.pumpAndSettle();
    final fade = tester.widget<FadeTransition>(
      find.descendant(of: find.byType(Skeleton), matching: find.byType(FadeTransition)),
    );
    expect(fade.opacity.value, 1);
  });

  testWidgets('a disabled OCard does not react', (tester) async {
    var taps = 0;
    await tester.pumpWidget(host(Column(children: [
      OCard(onTap: () => taps++, child: const Text('так')),
      OCard(onTap: () => taps++, enabled: false, child: const Text('ні')),
    ])));
    await tester.tap(find.text('так'));
    await tester.tap(find.text('ні'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(taps, 1);
  });

  testWidgets('showOSheet has one drag handle and keeps the bar above the keyboard',
      (tester) async {
    useScreen(tester, width: 320, height: 640);
    await tester.pumpWidget(host(Builder(
      builder: (context) => TextButton(
        onPressed: () => showOSheet<void>(
          context,
          title: 'У план',
          actionBar: ActionBar(primaryLabel: 'Додати', onPrimary: () {}),
          child: const TextField(),
        ),
        child: const Text('відкрити'),
      ),
    )));
    await tester.tap(find.text('відкрити'));
    await tester.pumpAndSettle();
    final handles = find.byWidgetPredicate((w) => w.runtimeType.toString() == '_DragHandle');
    expect(handles, findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(tester.getBottomLeft(find.byType(ActionBar)).dy, lessThanOrEqualTo(340));
  });
}
