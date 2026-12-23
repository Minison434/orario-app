import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';

void main() {
  // Walks the app through a lifecycle round trip, like switching away and back.
  Future<void> resume(WidgetTester tester) async {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pump();
    // Lets the zero-length timer armed on resume fire.
    await tester.pump(const Duration(milliseconds: 1));
  }

  testWidgets('todayProvider moves to the next day while the app runs', (tester) async {
    var now = DateTime(2026, 10, 14, 23, 59);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    container.listen(todayProvider, (_, _) {});
    expect(container.read(todayProvider), DateTime.utc(2026, 10, 14));

    now = DateTime(2026, 10, 15, 0, 0, 5);
    await tester.pump(const Duration(minutes: 2));
    expect(container.read(todayProvider), DateTime.utc(2026, 10, 15));
    container.dispose();
  });

  testWidgets('todayProvider moves to the next day on resume', (tester) async {
    var now = DateTime(2026, 10, 14, 23, 59);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    container.listen(todayProvider, (_, _) {});
    expect(container.read(todayProvider), DateTime.utc(2026, 10, 14));

    now = DateTime(2026, 10, 15, 0, 0, 5);
    await resume(tester);
    expect(container.read(todayProvider), DateTime.utc(2026, 10, 15));
    container.dispose();
  });

  testWidgets('the planner follows today after a day change on resume', (tester) async {
    var now = DateTime(2026, 10, 14, 23, 59);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    container.listen(todayProvider, (_, _) {});
    container.listen(plannerViewProvider, (_, _) {});
    expect(container.read(plannerViewProvider).anchor, DateTime.utc(2026, 10, 14));

    now = DateTime(2026, 10, 15, 0, 0, 5);
    await resume(tester);
    expect(container.read(plannerViewProvider).anchor, DateTime.utc(2026, 10, 15));
    container.dispose();
  });

  testWidgets('the planner does not jump on a day change after the user moved it', (tester) async {
    var now = DateTime(2026, 10, 14, 23, 59);
    final container = ProviderContainer(
      overrides: [clockProvider.overrideWithValue(() => now)],
    );
    container.listen(todayProvider, (_, _) {});
    container.listen(plannerViewProvider, (_, _) {});
    container.read(plannerViewProvider.notifier).shift(1);
    expect(container.read(plannerViewProvider).anchor, DateTime.utc(2026, 10, 21));

    now = DateTime(2026, 10, 15, 0, 0, 5);
    await resume(tester);
    expect(container.read(plannerViewProvider).anchor, DateTime.utc(2026, 10, 21));
    container.dispose();
  });
}
