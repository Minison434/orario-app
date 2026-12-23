import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/widgets/widgets.dart';

import 'helpers.dart';

void main() {
  testWidgets('the main button takes all the width left by the leading widget', (tester) async {
    // The real font: the square test font is too wide to keep one row.
    await tester.runAsync(() async {
      final bytes = File('assets/fonts/Manrope-Variable.ttf').readAsBytesSync();
      await (FontLoader('Manrope')..addFont(Future.value(ByteData.sublistView(bytes)))).load();
    });
    useScreen(tester, width: 412);
    await tester.pumpWidget(host(
      ActionBar(
        primaryLabel: 'Додати в покупки',
        onPrimary: () {},
        leading: QtyStepper(value: 4, onChanged: (_) {}),
      ),
    ));

    final button = tester.getRect(find.byType(FilledButton));
    final stepper = tester.getRect(find.byType(QtyStepper));
    expect(button.right, 412 - Gap.lg);
    expect(button.left, stepper.right + Gap.md);
    expect(stepper.left, Gap.lg);
    // One line of text: the button keeps its minimum height.
    expect(button.height, 52);
  });
}
