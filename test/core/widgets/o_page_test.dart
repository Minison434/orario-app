import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/widgets/widgets.dart';

import 'helpers.dart';

const _title = 'Налаштування харчування родини';

Widget _page({double scale = 1, ThemeData? theme, bool slivers = false}) => host(
      slivers
          ? OPage.slivers(
              title: _title,
              slivers: [
                SliverList.builder(
                  itemCount: 30,
                  itemBuilder: (_, i) => SizedBox(height: 56, child: Text('Рядок $i')),
                ),
              ],
            )
          : OPage(
              title: _title,
              subtitle: 'Понеділок, 22 грудня',
              showBack: true,
              actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.share_rounded))],
              bottomBar: ActionBar(primaryLabel: 'Зберегти', onPrimary: () {}),
              children: [for (var i = 0; i < 30; i++) SizedBox(height: 56, child: Text('Рядок $i'))],
            ),
      theme: theme,
      textScale: scale,
      scroll: false,
    );

void main() {
  for (final theme in themes.entries) {
    for (final scale in [1.0, 2.0]) {
      for (final slivers in [false, true]) {
        testWidgets(
            '${theme.key}, text x$scale, slivers $slivers: the title is whole, then pinned',
            (tester) async {
          useScreen(tester);
          await tester.pumpWidget(_page(scale: scale, theme: theme.value(), slivers: slivers));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          // The expanded title ends above the content: nothing is cut.
          final title = tester.getRect(find.text(_title));
          expect(title.bottom, lessThan(tester.getTopLeft(find.text('Рядок 0')).dy));
          expect(title.right, lessThanOrEqualTo(320));

          await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          final pinned = tester.widgetList<Text>(find.text(_title)).where((t) => t.maxLines == 1);
          expect(pinned, hasLength(1));
        });
      }
    }
  }

  testWidgets('no back button on a first screen, one after a push', (tester) async {
    await tester.pumpWidget(host(
      Builder(
        builder: (context) => OPage(
          title: 'Сьогодні',
          children: [
            TextButton(
              onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
                builder: (_) => const OPage(title: 'Далі', children: []),
              )),
              child: const Text('далі'),
            ),
          ],
        ),
      ),
      scroll: false,
    ));
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
    await tester.tap(find.text('далі'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.arrow_back_rounded), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Далі'), findsNothing);
  });

  testWidgets('a sheet above a first screen is not a way back', (tester) async {
    var title = 'План';
    late StateSetter rebuild;
    late BuildContext page;
    await tester.pumpWidget(host(
      StatefulBuilder(builder: (context, setState) {
        rebuild = setState;
        page = context;
        return OPage(title: title, children: const []);
      }),
      scroll: false,
    ));

    showOSheet<void>(page, title: 'Лист', child: const Text('вміст'));
    await tester.pumpAndSettle();
    rebuild(() => title = 'Тиждень');
    await tester.pumpAndSettle();
    expect(find.text('вміст'), findsOneWidget);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);

    Navigator.of(page).pop();
    await tester.pumpAndSettle();
    expect(find.text('вміст'), findsNothing);
    expect(find.byIcon(Icons.arrow_back_rounded), findsNothing);
  });

  Widget actionsPage({
    required String title,
    bool back = false,
    int actions = 1,
    double scale = 1,
  }) =>
      host(
        OPage(
          title: title,
          subtitle: 'Понеділок, 22 грудня',
          showBack: back,
          actions: [
            for (var i = 0; i < actions; i++)
              IconButton(onPressed: () {}, icon: const Icon(Icons.share_rounded)),
          ],
          children: const [Text('Зміст')],
        ),
        textScale: scale,
        scroll: false,
      );

  for (final back in [false, true]) {
    testWidgets('a short title shares the row with the actions, back $back', (tester) async {
      useScreen(tester, width: 400);
      await tester.pumpWidget(actionsPage(title: 'Покупки', back: back));
      await tester.pumpAndSettle();
      final title = tester.getRect(find.text('Покупки'));
      final button = tester.getRect(find.byType(IconButton).last);
      expect(title.center.dy, closeTo(button.center.dy, 1));
      expect(title.right, lessThanOrEqualTo(button.left));
      expect(button.width, greaterThanOrEqualTo(48));
      expect(button.height, greaterThanOrEqualTo(48));
      expect(tester.getTopLeft(find.text('Понеділок, 22 грудня')).dy,
          greaterThanOrEqualTo(title.bottom));
    });
  }

  testWidgets('a long title goes under the back button and the actions', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(actionsPage(title: _title, back: true));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text(_title)).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.byIcon(Icons.arrow_back_rounded)).dy));
  });

  testWidgets('a title that does not fit beside many actions goes below', (tester) async {
    useScreen(tester);
    await tester.pumpWidget(actionsPage(title: 'Покупки', actions: 4));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // The actions row goes under the title and the subtitle.
    expect(tester.getTopLeft(find.byType(IconButton).first).dy,
        greaterThanOrEqualTo(tester.getBottomLeft(find.text('Покупки')).dy));
  });

  for (final back in [false, true]) {
    testWidgets('320 wide, text x2, back $back: no overflow, the title is whole', (tester) async {
      useScreen(tester);
      await tester.pumpWidget(actionsPage(title: 'Сьогодні', back: back, actions: 2, scale: 2));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final title = tester.getRect(find.text('Сьогодні'));
      expect(title.right, lessThanOrEqualTo(320));
      expect(title.bottom,
          lessThanOrEqualTo(tester.getTopLeft(find.text('Понеділок, 22 грудня')).dy));
    });
  }
}
