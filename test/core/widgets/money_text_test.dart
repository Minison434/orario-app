import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s4.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/widgets/widgets.dart';

import 'helpers.dart';

void main() {
  testWidgets('MoneyText groups thousands', (tester) async {
    await tester.pumpWidget(host(const MoneyText(Money.uah(1493, 90), approximate: true)));
    expect(find.text(SS4.atLeast('1\u00A0493,90 грн')), findsOneWidget);
  });
}
