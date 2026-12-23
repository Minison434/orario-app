import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/l10n/strings.dart';
import 'package:my_app/features/shopping/data/store_providers.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/domain/store_options.dart';
import 'package:my_app/features/shopping/presentation/store_options_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

StoreOption option(String chain) => StoreOption(
      chainId: chain,
      cityId: 'kyiv',
      list: const ShoppingList(items: []),
      demoItems: 0,
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('only the chosen store shows; the others open on request', (tester) async {
    final silpo = option('silpo');
    final fora = option('fora');
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Scaffold(body: SingleChildScrollView(child: StoreOptionsSection()))),
      GoRoute(path: '/location', builder: (_, _) => const SizedBox()),
    ]);
    addTearDown(router.dispose);
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));

    await tester.pumpWidget(ProviderScope(
      overrides: [
        storeOptionsProvider.overrideWithValue([silpo, fora]),
        selectedStoreOptionProvider.overrideWithValue(silpo),
      ],
      child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();

    // Folded: the chosen store and its sum only.
    expect(find.text('Сільпо ·'), findsOneWidget);
    expect(find.text('Фора'), findsNothing);
    expect(find.text(S.whereToBuyHint), findsNothing);

    // Open: both stores and the hint.
    await tester.tap(find.byKey(const ValueKey('store_row')));
    await tester.pump();
    expect(find.text('Сільпо'), findsOneWidget);
    expect(find.text('Фора'), findsOneWidget);
    expect(find.text(S.whereToBuyHint), findsOneWidget);

    // Fold again.
    await tester.tap(find.byKey(const ValueKey('store_row')));
    await tester.pump();
    expect(find.text('Фора'), findsNothing);
  });
}
