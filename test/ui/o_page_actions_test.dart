import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/widgets/widgets.dart';

import '../core/widgets/helpers.dart';

const _title = 'Налаштування харчування родини';
const _action = 'Додати до списку покупок';

Widget _page() => host(
      OPage(
        title: _title,
        actions: [
          SizedBox(
            width: 200,
            height: Gap.minTouch,
            child: TextButton(
              key: const ValueKey('wide_action'),
              onPressed: () {},
              child: const Text(_action),
            ),
          ),
        ],
        children: const [Text('Зміст')],
      ),
      scroll: false,
    );

void main() {
  testWidgets('narrow screen: the wide action goes under the title', (tester) async {
    useScreen(tester, width: 320, height: 640);
    await tester.pumpWidget(_page());
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final title = tester.getRect(find.text(_title));
    final button = tester.getRect(find.byKey(const ValueKey('wide_action')));
    expect(button.top, greaterThanOrEqualTo(title.bottom));
  });

  testWidgets('wide screen: the title and the action share a row', (tester) async {
    useScreen(tester, width: 900, height: 700);
    await tester.pumpWidget(host(
      OPage(
        title: 'Покупки',
        actions: [
          SizedBox(
            width: 200,
            height: Gap.minTouch,
            child: TextButton(
              key: const ValueKey('wide_action'),
              onPressed: () {},
              child: const Text(_action),
            ),
          ),
        ],
        children: const [Text('Зміст')],
      ),
      scroll: false,
    ));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    final title = tester.getRect(find.text('Покупки'));
    final button = tester.getRect(find.byKey(const ValueKey('wide_action')));
    expect(title.center.dy, closeTo(button.center.dy, 1));
  });
}
