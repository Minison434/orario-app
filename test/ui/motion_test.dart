import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/ui/motion.dart';

Widget host(Widget child, {bool disableAnimations = false}) => MediaQuery(
      data: MediaQueryData(disableAnimations: disableAnimations),
      child: MaterialApp(home: Scaffold(body: Center(child: child))),
    );

void main() {
  test('no animation is longer than a quarter of a second', () {
    expect(motionFast.inMilliseconds, lessThanOrEqualTo(250));
    expect(motionMedium.inMilliseconds, lessThanOrEqualTo(250));
  });

  testWidgets('motion() is zero when the phone asks to remove animations', (tester) async {
    late Duration on;
    late Duration off;
    await tester.pumpWidget(host(Builder(builder: (c) {
      on = motion(c);
      return const SizedBox();
    })));
    await tester.pumpWidget(host(
      Builder(builder: (c) {
        off = motion(c);
        return const SizedBox();
      }),
      disableAnimations: true,
    ));
    expect(on, motionMedium);
    expect(off, Duration.zero);
  });

  testWidgets('a changing number is replaced softly and ends as one text', (tester) async {
    Widget number(int n) => host(SoftSwitcher(valueKey: n, child: Text('$n')));
    await tester.pumpWidget(number(1));
    await tester.pumpWidget(number(2));
    await tester.pump(const Duration(milliseconds: 60));
    // For a moment both are there, then only the new one.
    expect(find.text('1'), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('1'), findsNothing);
    expect(find.text('2'), findsOneWidget);
  });

  testWidgets('a new dish fades in and is fully visible after it', (tester) async {
    await tester.pumpWidget(host(const FadeIn(child: Text('Борщ'))));
    await tester.pump(const Duration(milliseconds: 40));
    final mid = tester.widget<Opacity>(find.byType(Opacity)).opacity;
    expect(mid, lessThan(1));
    await tester.pumpAndSettle();
    expect(find.text('Борщ'), findsOneWidget);
  });

  testWidgets('a list that grows does it smoothly, and at once without animations', (tester) async {
    Widget list(int n, {bool off = false}) => host(
          SoftSize(child: Column(mainAxisSize: MainAxisSize.min, children: [for (var i = 0; i < n; i++) const SizedBox(height: 50, width: 50)])),
          disableAnimations: off,
        );
    await tester.pumpWidget(list(1));
    await tester.pumpWidget(list(3));
    await tester.pump(const Duration(milliseconds: 60));
    final mid = tester.getSize(find.byType(SoftSize)).height;
    expect(mid, greaterThan(50));
    expect(mid, lessThan(150));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(SoftSize)).height, 150);

    await tester.pumpWidget(list(1, off: true));
    await tester.pump();
    expect(tester.getSize(find.byType(SoftSize)).height, 50);
  });
}
