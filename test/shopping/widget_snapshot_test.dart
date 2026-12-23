import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:my_app/core/money/money.dart';
import 'package:my_app/core/router/app_router.dart';
import 'package:my_app/core/units/quantity.dart';
import 'package:my_app/features/auth/data/auth_providers.dart';
import 'package:my_app/features/auth/domain/auth.dart';
import 'package:my_app/features/budget/domain/budget_store.dart';
import 'package:my_app/features/family_group/data/data_scope.dart';
import 'package:my_app/features/planner/data/planner_providers.dart';
import 'package:my_app/features/planner/domain/meal_plan.dart';
import 'package:my_app/features/planner/domain/plan_store.dart';
import 'package:my_app/features/prices/domain/price.dart';
import 'package:my_app/features/prices/domain/price_book.dart';
import 'package:my_app/features/recipes/domain/ingredient.dart';
import 'package:my_app/features/shopping/data/shopping_period.dart';
import 'package:my_app/features/shopping/data/shopping_providers.dart';
import 'package:my_app/features/shopping/data/widget_snapshot.dart';
import 'package:my_app/features/shopping/data/widget_sync.dart';
import 'package:my_app/features/shopping/domain/checked_store.dart';
import 'package:my_app/features/shopping/domain/extra_items.dart';
import 'package:my_app/features/shopping/domain/shopping_list.dart';
import 'package:my_app/features/shopping/domain/shopping_list_builder.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _today = DateTime.utc(2026, 10, 14);
final _week = DateRange.week(_today);

/// [packs] packs of [grams] each.
ShoppingItem _priced(String name, Aisle aisle, int packs, int grams) {
  final size = Quantity(grams * 1000, Dimension.mass);
  return ShoppingItem(
    ingredientId: name,
    name: name,
    aisle: aisle,
    needed: Quantity(packs * grams * 1000, Dimension.mass),
    issue: ShoppingIssue.none,
    price: Price(
      ingredientId: name,
      storeId: 'silpo_kyiv',
      cityId: 'kyiv',
      price: const Money(100),
      packSize: size,
      observedAt: DateTime.utc(2026, 10, 1),
      sourceType: PriceSourceType.siteCollection,
      sourceRef: 'silpo',
      confidence: Confidence.high,
    ),
    packs: packs,
    cost: Money(packs * 100),
  );
}

ShoppingItem _unpriced(String name, Aisle aisle) => ShoppingItem(
      ingredientId: name,
      name: name,
      aisle: aisle,
      needed: const Quantity(200000, Dimension.mass),
      issue: ShoppingIssue.noPrice,
    );

Map<String, dynamic> _decode(String json) => jsonDecode(json) as Map<String, dynamic>;

String _snapshot({
  List<ShoppingItem> items = const [],
  Set<String> marks = const {},
  List<ExtraItem> extras = const [],
}) =>
    buildWidgetSnapshot(
      uid: 'me',
      group: 'g1',
      range: _week,
      list: ShoppingList(items: items),
      marks: marks,
      extras: extras,
    );

/// Builds the same list whatever the plan and the range are.
class _FixedBuilder extends ShoppingListBuilder {
  _FixedBuilder(this.list)
      : super(priceBook: const PriceBook([]), ingredients: const {}, recipes: const {});

  final ShoppingList list;

  @override
  ShoppingList build(MealPlan plan, {required String cityId, DateRange? range}) => list;
}

class _Scope extends Notifier<DataScope> {
  @override
  DataScope build() => const GroupScope('g1');

  void set(DataScope scope) => state = scope;
}

final _scope = NotifierProvider<_Scope, DataScope>(_Scope.new);

class _Plan implements PlanStore {
  _Plan(this.stream);
  final Stream<List<PlanEntry>> stream;
  @override
  Stream<List<PlanEntry>> watch() => stream;
  @override
  Future<void> save(List<PlanEntry> entries) async {}
}

class _Checked implements CheckedStore {
  _Checked(this.stream);
  final Stream<Set<String>> stream;
  @override
  Stream<Set<String>> watch() => stream;
  @override
  Future<void> setChecked(String key, bool checked) async {}
}

/// Group "g1" answers at once; "g2" only when the test says so.
class _Factory implements GroupDataFactory {
  _Factory(this.g1Marks);

  final Set<String> g1Marks;
  final g2Plan = StreamController<List<PlanEntry>>();
  final g2Marks = StreamController<Set<String>>();

  @override
  PlanStore plan(String groupId) =>
      _Plan(groupId == 'g1' ? Stream.value(const []) : g2Plan.stream);
  @override
  CheckedStore checked(String groupId) =>
      _Checked(groupId == 'g1' ? Stream.value(g1Marks) : g2Marks.stream);
  @override
  BudgetStore budget(String groupId) => throw UnimplementedError();
}

/// Lets the chain of providers and writes finish. Counted in event loop turns,
/// not in milliseconds: a busy machine may need more than any fixed time.
Future<void> _settle() async {
  for (var i = 0; i < 50; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

/// The provider and the writer wired together, as the app does it.
class _Rig {
  _Rig() {
    final milk = _priced('Молоко', Aisle.dairy, 1, 1000);
    final beet = _priced('Буряк', Aisle.produce, 6, 100);
    factory = _Factory({itemKey(_week, milk)});
    auth.add(const AuthUser(uid: 'me'));
    container = ProviderContainer(overrides: [
      todayProvider.overrideWithValue(_today),
      authUserProvider.overrideWith((ref) => auth.stream),
      groupDataFactoryProvider.overrideWithValue(factory),
      dataScopeProvider.overrideWith((ref) => ref.watch(_scope)),
      shoppingBuilderProvider.overrideWithValue(_FixedBuilder(ShoppingList(items: [milk, beet]))),
    ]);
    addTearDown(container.dispose);
    final writer = ShoppingWidgetWriter(() async => updates++);
    container.listen(
      widgetStateProvider,
      (_, next) => writer.apply(next),
      fireImmediately: true,
    );
  }

  final auth = StreamController<AuthUser?>();
  late final _Factory factory;
  late final ProviderContainer container;
  var updates = 0;

  ShoppingWidgetState get state => container.read(widgetStateProvider);

  void scope(DataScope scope) => container.read(_scope.notifier).set(scope);

  Future<String?> stored() async =>
      (await SharedPreferences.getInstance()).getString(widgetSnapshotKey);

  List<String> names(String json) =>
      [for (final row in _decode(json)['items'] as List) (row as Map)['t'] as String];
}

class _Bridge implements WidgetBridge {
  _Bridge({this.open = false});

  bool open;
  var updates = 0;

  @override
  Future<void> update() async => updates++;

  @override
  Future<bool> takeOpenShopping() async {
    final result = open;
    open = false;
    return result;
  }
}

GoRouter _router() => GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => const Text('start page')),
      GoRoute(path: '/shopping', builder: (_, _) => const Text('shopping page')),
      GoRoute(path: '/own-recipe/new', builder: (_, _) => const Text('form page')),
    ]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  group('snapshot', () {
    test('has unbought lines in screen order, then unchecked extras', () {
      final milk = _priced('Молоко', Aisle.dairy, 2, 350);
      final beet = _priced('Буряк', Aisle.produce, 6, 100);
      final bought = _priced('Сир', Aisle.dairy, 1, 200);
      final json = _decode(_snapshot(
        items: [_unpriced('Рис', Aisle.grocery), milk, bought, beet],
        marks: {itemKey(_week, bought)},
        extras: const [
          ExtraItem(id: '1', title: 'Мило'),
          ExtraItem(id: '2', title: 'Хліб', checked: true),
        ],
      ));
      expect(json, {
        'v': 1,
        'uid': 'me',
        'group': 'g1',
        'start': '2026-10-12',
        'end': '2026-10-18',
        'total': 4,
        'planned': true,
        'items': [
          {'t': 'Буряк', 'q': '600 г'},
          {'t': 'Молоко', 'q': '2 × 350 г'},
          {'t': 'Рис', 'q': '200 г'},
          {'t': 'Мило', 'q': ''},
        ],
      });
    });

    test('keeps 12 rows and the full count', () {
      final json = _decode(_snapshot(
        extras: [for (var i = 0; i < 15; i++) ExtraItem(id: '$i', title: 'item $i')],
      ));
      expect(json['total'], 15);
      expect(json['items'], hasLength(12));
    });

    test('an empty list has total 0', () {
      final json = _decode(_snapshot());
      expect(json['total'], 0);
      expect(json['items'], isEmpty);
    });
  });

  group('period and planned', () {
    test('the widget keeps the current week when the Shopping screen shows next week', () async {
      final rig = _Rig();
      await _settle();
      rig.container.read(shoppingPeriodProvider.notifier).select(ShoppingPeriod.nextWeek);
      await _settle();
      final json = _decode(rig.state.json!);
      expect(json['start'], '2026-10-12');
      expect(json['end'], '2026-10-18');
    });

    test('an empty plan without hand-added items is not planned', () async {
      final rig = _Rig();
      await _settle();
      expect(_decode(rig.state.json!)['planned'], false);
    });
  });

  group('writer', () {
    test('writes once and tells only about real changes', () async {
      final rig = _Rig();
      await _settle();
      final json = await rig.stored();
      expect(rig.names(json!), ['Буряк']);
      expect(rig.updates, 1);

      var again = 0;
      await ShoppingWidgetWriter(() async => again++).apply(rig.state);
      expect(again, 0);
      expect(await rig.stored(), json);
    });

    test('a waiting scope with the same person keeps the snapshot', () async {
      final rig = _Rig();
      await _settle();
      final json = await rig.stored();
      rig.scope(const WaitingScope());
      await _settle();
      expect(rig.state.json, isNull);
      expect(await rig.stored(), json);
      expect(rig.updates, 1);
    });

    test('sign-out (and account deletion) erases the snapshot', () async {
      final rig = _Rig();
      await _settle();
      rig.scope(const WaitingScope());
      rig.auth.add(null);
      await _settle();
      expect(await rig.stored(), isNull);
      expect(rig.updates, 2);
    });

    test('another group: old items are erased and never written again while loading', () async {
      final rig = _Rig();
      await _settle();
      rig.scope(const GroupScope('g2'));
      await _settle();
      expect(rig.state.group, 'g2');
      expect(rig.state.json, isNull);
      expect(await rig.stored(), isNull);
      expect(rig.updates, 2);

      rig.factory.g2Plan.add(const []);
      await _settle();
      expect(await rig.stored(), isNull); // the marks are still loading

      rig.factory.g2Marks.add(const {});
      await _settle();
      final json = (await rig.stored())!;
      expect(_decode(json)['group'], 'g2');
      expect(rig.names(json), ['Буряк', 'Молоко']);
      expect(rig.updates, 3);
    });

    test('a failed scope erases the snapshot', () async {
      final rig = _Rig();
      await _settle();
      rig.scope(const FailedScope('no network'));
      await _settle();
      expect(await rig.stored(), isNull);
      expect(rig.updates, 2);
    });

    test('an unreadable snapshot is removed even before the sign-in is known', () async {
      SharedPreferences.setMockInitialValues({widgetSnapshotKey: 'garbage'});
      var updates = 0;
      await ShoppingWidgetWriter(() async => updates++).apply(const ShoppingWidgetState());
      expect((await SharedPreferences.getInstance()).get(widgetSnapshotKey), isNull);
      expect(updates, 1);
    });
  });

  group('sync', () {
    const ready = ShoppingWidgetState(uid: '', group: '', json: '{"uid":"","group":""}');

    testWidgets('updates the widget and opens Shopping after a widget tap', (tester) async {
      final bridge = _Bridge(open: true);
      final router = _router();
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          widgetBridgeProvider.overrideWithValue(bridge),
          widgetStateProvider.overrideWithValue(ready),
          routerProvider.overrideWithValue(router),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => ShoppingWidgetSync(child: child!),
        ),
      ));
      await tester.pumpAndSettle();
      expect(bridge.updates, 1);
      expect(find.text('shopping page'), findsOneWidget);
    });

    testWidgets('a widget tap keeps an open recipe form', (tester) async {
      final bridge = _Bridge(open: false);
      final router = _router();
      addTearDown(router.dispose);
      await tester.pumpWidget(ProviderScope(
        overrides: [
          widgetBridgeProvider.overrideWithValue(bridge),
          widgetStateProvider.overrideWithValue(ready),
          routerProvider.overrideWithValue(router),
        ],
        child: MaterialApp.router(
          routerConfig: router,
          builder: (_, child) => ShoppingWidgetSync(child: child!),
        ),
      ));
      router.push('/own-recipe/new');
      await tester.pumpAndSettle();
      bridge.open = true;
      for (final state in [AppLifecycleState.inactive, AppLifecycleState.resumed]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
      expect(bridge.open, isFalse);
      expect(find.text('form page'), findsOneWidget);
    });

    testWidgets('does nothing without a bridge', (tester) async {
      var watched = false;
      await tester.pumpWidget(ProviderScope(
        overrides: [
          widgetBridgeProvider.overrideWithValue(null),
          widgetStateProvider.overrideWith((ref) {
            watched = true;
            return ready;
          }),
        ],
        child: const ShoppingWidgetSync(child: SizedBox.shrink()),
      ));
      await tester.pumpAndSettle();
      expect(watched, isFalse);
    });
  });
}
