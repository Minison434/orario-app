// The data behind the Android home-screen widget "Купити": a small copy of the
// unbought list, kept in shared_preferences for the native side to read. It is
// a derived cache, so it is deliberately not part of the backup keys.
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../auth/data/auth_providers.dart';
import '../../family_group/data/data_scope.dart';
import '../../planner/data/planner_providers.dart';
import '../../planner/domain/meal_plan.dart';
import '../../recipes/data/seed_repository.dart';
import '../domain/extra_items.dart';
import '../domain/shopping_list.dart';
import '../presentation/shopping_amounts.dart';
import 'extra_items_provider.dart';
import 'shopping_providers.dart';

/// Preference key of the snapshot; natively it is "flutter." + this key in
/// the "FlutterSharedPreferences" file.
const widgetSnapshotKey = 'widget_shopping_v1';

/// Most rows kept in the snapshot.
const _maxRows = 12;

String _isoDate(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// The snapshot JSON: unbought plan lines in the order of the Shopping screen,
/// then unchecked hand-added items. "total" counts all of them, "items" holds
/// the first [_maxRows]. "planned" is false when nothing is planned for the range
/// and there are no hand-added items (the widget then shows a hint instead of a list).
String buildWidgetSnapshot({
  required String uid,
  required String group,
  required DateRange range,
  required ShoppingList list,
  required Set<String> marks,
  required List<ExtraItem> extras,
  bool planned = true,
}) {
  final rows = <Map<String, String>>[
    for (final aisle in list.byAisle.values)
      for (final item in aisle)
        if (!isBought(marks, range, item))
          {
            't': item.name,
            'q': item.issue == ShoppingIssue.none ? buyText(item) : neededText(item.needed),
          },
    for (final extra in extras)
      if (!extra.checked) {'t': extra.title, 'q': ''},
  ];
  return jsonEncode({
    'v': 1,
    'uid': uid,
    'group': group,
    'start': _isoDate(range.start),
    'end': _isoDate(range.end),
    'total': rows.length,
    'planned': planned,
    'items': rows.take(_maxRows).toList(),
  });
}

/// What the widget copy should be right now.
class ShoppingWidgetState {
  const ShoppingWidgetState({this.failed = false, this.uid, this.group, this.json});

  /// The group data cannot be read: nothing may stay on the home screen.
  final bool failed;

  /// '' for a guest, null while the sign-in is not settled.
  final String? uid;

  /// '' for personal data, null while the scope is not known.
  final String? group;

  /// The snapshot to store; null while the data is not ready.
  final String? json;

  @override
  bool operator ==(Object other) =>
      other is ShoppingWidgetState &&
      other.failed == failed &&
      other.uid == uid &&
      other.group == group &&
      other.json == json;

  @override
  int get hashCode => Object.hash(failed, uid, group, json);
}

/// After a change of owner an AsyncNotifier still holds the previous value
/// while it loads; such a value must never be used.
bool _ready(AsyncValue<Object?> value) => value.hasValue && !value.isLoading && !value.hasError;

final widgetStateProvider = Provider<ShoppingWidgetState>((ref) {
  final auth = ref.watch(authUserProvider);
  final uid = auth.hasValue && !auth.isLoading ? (auth.value?.uid ?? '') : null;

  var failed = false;
  String? group;
  switch (ref.watch(dataScopeProvider)) {
    case PersonalScope():
      group = '';
    case GroupScope(:final groupId):
      group = groupId;
    case WaitingScope():
      break;
    case FailedScope():
      failed = true;
  }

  final plan = ref.watch(mealPlanProvider);
  final marks = ref.watch(checkedItemsProvider);
  final extras = ref.watch(extraItemsProvider);
  // The widget always shows the current week, whatever period the Shopping screen has.
  final range = DateRange.week(ref.watch(todayProvider));
  final builder = ref.watch(shoppingBuilderProvider);
  final planValue = plan.value;
  final list = planValue == null || builder == null
      ? null
      : builder.build(
          planValue,
          cityId: ref.watch(selectedCityProvider).id,
          range: range,
        );

  String? json;
  if (uid != null &&
      group != null &&
      !failed &&
      list != null &&
      _ready(plan) &&
      _ready(marks) &&
      _ready(extras)) {
    json = buildWidgetSnapshot(
      uid: uid,
      group: group,
      range: range,
      list: list,
      marks: marks.requireValue,
      extras: extras.requireValue,
      planned: plan.requireValue.entriesIn(range).isNotEmpty || extras.requireValue.isNotEmpty,
    );
  }
  return ShoppingWidgetState(failed: failed, uid: uid, group: group, json: json);
});

/// Keeps the stored snapshot in step with [ShoppingWidgetState].
class ShoppingWidgetWriter {
  ShoppingWidgetWriter(this.onChanged);

  /// Called after something was actually removed or written.
  final Future<void> Function() onChanged;

  Future<void> _queue = Future.value();

  /// Applies [state] after all earlier ones. Never fails: the widget is not
  /// worth a crash.
  Future<void> apply(ShoppingWidgetState state) =>
      _queue = _queue.then((_) => _apply(state)).catchError((Object _) {});

  Future<void> _apply(ShoppingWidgetState state) async {
    final prefs = await SharedPreferences.getInstance();
    var stored = prefs.get(widgetSnapshotKey);
    var changed = false;
    if (stored != null && _mustErase(stored, state)) {
      await prefs.remove(widgetSnapshotKey);
      stored = null;
      changed = true;
    }
    final json = state.json;
    if (json != null && json != stored) {
      await prefs.setString(widgetSnapshotKey, json);
      changed = true;
    }
    if (changed) await onChanged();
  }

  /// True when the stored copy may not belong to the current owner.
  static bool _mustErase(Object stored, ShoppingWidgetState state) {
    if (state.failed) return true;
    final owner = _owner(stored);
    if (owner == null) return true; // unreadable: treat as foreign
    final (uid, group) = owner;
    if (state.uid == null) return false;
    return uid != state.uid || (state.group != null && group != state.group);
  }

  static (String, String)? _owner(Object stored) {
    if (stored is! String) return null;
    try {
      final data = jsonDecode(stored);
      if (data is! Map) return null;
      final uid = data['uid'];
      final group = data['group'];
      return uid is String && group is String ? (uid, group) : null;
    } on FormatException {
      return null;
    }
  }
}
