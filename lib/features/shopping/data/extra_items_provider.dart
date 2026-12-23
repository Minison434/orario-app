import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../domain/extra_items.dart';

const _extrasKey = 'shopping_extras_v1';

/// Things added by hand to the shopping list, kept on this device only (they
/// are not part of a shared family list).
class ExtraItemsNotifier extends AsyncNotifier<List<ExtraItem>> {
  Future<void> _queue = Future.value();

  /// Runs one mutation after the previous one and after the initial load.
  Future<T> _locked<T>(Future<T> Function() op) {
    final r = _queue.then((_) async {
      await future;
      return op();
    });
    _queue = r.then((_) {}, onError: (_) {});
    return r;
  }

  @override
  Future<List<ExtraItem>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return parseExtras(await readSafe(prefs, _extrasKey, isExtrasIntact));
  }

  List<ExtraItem> get _items => [...?state.value];

  Future<void> _save(List<ExtraItem> items) async {
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(prefs, _extrasKey, encodeExtras(items), intact: isExtrasIntact);
    state = AsyncData(items);
  }

  /// Adds an item; returns false when the text is not a valid name or the list is full.
  Future<bool> add(String rawTitle) => _locked(() async {
        final title = cleanExtraTitle(rawTitle);
        final items = _items;
        if (title == null || items.length >= maxExtraItems) return false;
        final id = '${DateTime.now().microsecondsSinceEpoch}-${items.length}';
        await _save([...items, ExtraItem(id: id, title: title)]);
        return true;
      });

  Future<void> toggle(String id) => _locked(() =>
      _save([for (final i in _items) i.id == id ? i.copyWith(checked: !i.checked) : i]));

  Future<void> remove(String id) => _locked(() => _save(_items.where((i) => i.id != id).toList()));

  Future<void> clearChecked() => _locked(() => _save(_items.where((i) => !i.checked).toList()));
}

final extraItemsProvider =
    AsyncNotifierProvider<ExtraItemsNotifier, List<ExtraItem>>(ExtraItemsNotifier.new);

/// The items; empty while loading.
final extraItemsValueProvider =
    Provider<List<ExtraItem>>((ref) => ref.watch(extraItemsProvider).value ?? const []);
