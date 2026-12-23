import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s8.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/legal/presentation/legal_screens.dart';

void main() {
  testWidgets('the data sources open in place on tap', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: AboutScreen(appName: 'Orario', version: '1.0.0')));
    await tester.pumpAndSettle();
    expect(find.text(S.aboutSourcesBody), findsNothing);

    await tester.tap(find.text(S.aboutSources));
    await tester.pumpAndSettle();
    expect(find.text(S.aboutSourcesBody), findsOneWidget);
    expect(find.byType(AboutScreen), findsOneWidget);
  });

  testWidgets('the licences row registers both font licences', (tester) async {
    await tester.binding.setSurfaceSize(const Size(420, 1400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: AboutScreen(appName: 'Orario', version: '1.0.0')));
    await tester.pumpAndSettle();

    await tester.tap(find.text(SS8.licenses));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(LicensePage), findsOneWidget);

    final packages = await tester.runAsync(() async => [
          await for (final entry in LicenseRegistry.licenses) ...entry.packages,
        ]);
    expect(packages, containsAll(['Manrope', 'Unbounded']));
  });
}
