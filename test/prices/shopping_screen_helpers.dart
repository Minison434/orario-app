import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:my_app/app.dart';
import 'package:my_app/core/config/flavor.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/prices/domain/price.dart';

Future<void> settle(WidgetTester tester) async {
  await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
  await tester.pump(const Duration(milliseconds: 500));
  await tester.pump(const Duration(milliseconds: 500));
}

Future<void> pumpApp(
  WidgetTester tester,
  DateTime today, {
  Size size = const Size(420, 900),
}) async {
  await tester.binding.setSurfaceSize(size);
  addTearDown(() => tester.binding.setSurfaceSize(null));
  await tester.pumpWidget(ProviderScope(
    overrides: [
      appConfigProvider.overrideWithValue(
        const AppConfig(flavor: Flavor.dev, priceSource: PriceSourceType.siteCollection),
      ),
      todayProvider.overrideWithValue(today),
    ],
    child: const OrarioApp(),
  ));
  await settle(tester);
  await tester.tap(find.text(S.shopping).last);
  await settle(tester);
}

/// Opens the details sheet of an item (behind its price).
Future<void> openDetails(WidgetTester tester, String ingredientId) async {
  final price = find.byKey(ValueKey('details_$ingredientId'));
  await tester.ensureVisible(price);
  await tester.pump(const Duration(milliseconds: 300));
  await tester.tap(price);
  await settle(tester);
}
