import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/core/l10n/s_s9b.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/core/theme/app_theme.dart';
import 'package:my_app/core/widgets/widgets.dart';
import 'package:my_app/features/portion/data/portion_providers.dart';
import 'package:my_app/features/portion/domain/portion_profile.dart';
import 'package:my_app/features/portion/presentation/portion_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<ProviderContainer> _pump(WidgetTester tester) async {
  SharedPreferences.setMockInitialValues({});
  // A tall window so the lazy list builds every card.
  tester.view.physicalSize = const Size(800, 3000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  await tester.pumpWidget(UncontrolledProviderScope(
    container: container,
    child: const MaterialApp(home: PortionScreen()),
  ));
  await tester.pumpAndSettle();
  return container;
}

void main() {
  testWidgets('shows a plate and a slider for every dish group', (tester) async {
    await _pump(tester);
    expect(find.text(S.portionTitle), findsOneWidget);
    expect(find.byType(Slider), findsNWidgets(DishGroup.values.length));
    expect(find.text(SS9b.average(100)), findsOneWidget);
  });

  testWidgets('changing a percent updates the average and is saved', (tester) async {
    final container = await _pump(tester);
    await container.read(portionProfileProvider.notifier).setPercent(DishGroup.soup, 150);
    await tester.pumpAndSettle();
    expect(find.text(SS9b.average(110)), findsOneWidget); // (100*4 + 150) / 5
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('portion_profile_v1'), contains('"soup":150'));
  });

  testWidgets('dragging a slider saves the new percent', (tester) async {
    final container = await _pump(tester);
    await tester.drag(find.byType(Slider).first, const Offset(300, 0));
    await tester.pumpAndSettle();
    final p = container.read(portionProfileProvider).value!;
    expect(p.percentFor(DishGroup.potatoCutlet), greaterThan(100));
  });

  testWidgets('reset returns the standard portions', (tester) async {
    final container = await _pump(tester);
    await container.read(portionProfileProvider.notifier).setPercent(DishGroup.salad, 60);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(S.portionReset));
    await tester.pumpAndSettle();
    expect(container.read(portionProfileProvider).value!.average, 100);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString('portion_profile_v1'), isNull);
  });

  Future<void> openWith(WidgetTester tester, PortionProfileNotifier Function() notifier) async {
    final c = ProviderContainer(
      retry: (_, _) => null,
      overrides: [portionProfileProvider.overrideWith(notifier)],
    );
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: const MaterialApp(home: PortionScreen()),
    ));
    await tester.pump();
    await tester.pump();
  }

  testWidgets('loading shows a skeleton', (tester) async {
    await openWith(tester, _Loading.new);
    expect(find.byType(SkeletonList), findsOneWidget);
    expect(find.byType(Slider), findsNothing);
  });

  testWidgets('a read error shows the standard portions and says so', (tester) async {
    await openWith(tester, _Broken.new);
    expect(find.text(SS9b.readFailed), findsOneWidget);
    expect(find.text(SS9b.average(100)), findsOneWidget);
  });

  testWidgets('narrow phone with huge text does not overflow', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final c = ProviderContainer();
    addTearDown(c.dispose);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: c,
      child: MaterialApp(theme: AppTheme.light(), home: const PortionScreen()),
    ));
    await tester.pumpAndSettle();
    for (var i = 0; i < 20; i++) {
      await tester.drag(find.byType(CustomScrollView), const Offset(0, -400));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
  });
}

class _Loading extends PortionProfileNotifier {
  @override
  Future<PortionProfile> build() => Future.any([]);
}

class _Broken extends PortionProfileNotifier {
  @override
  Future<PortionProfile> build() async => throw StateError('broken');
}
