import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';

const _key = 'pantry_v1';

/// Most products that can be at home (a guard against a runaway list).
const maxPantry = 500;

/// "Є вдома" until the person changes it.
const defaultPantry = <String>{
  'salt',
  'sugar',
  'black_pepper',
  'sunflower_oil',
  'flour',
  'bay_leaf',
  'baking_powder',
  'vinegar',
  'paprika',
  'cinnamon',
  'chili_flakes',
  'curry_powder',
  'cornstarch',
};

/// True only when the stored list can be read back in full.
bool isPantryIntact(String raw) {
  try {
    final list = jsonDecode(raw);
    if (list is! List) return false;
    final unique = <String>{};
    for (final id in list) {
      if (id is! String || id.isEmpty || id.length > 80) return false;
      unique.add(id);
    }
    return unique.length <= maxPantry;
  } catch (_) {
    return false;
  }
}

/// Reads the stored ids. No value or an unreadable one gives [defaultPantry];
/// a stored empty list stays empty.
Set<String> parsePantry(String? source) {
  if (source == null) return defaultPantry;
  try {
    final raw = jsonDecode(source);
    if (raw is! List) return defaultPantry;
    return {
      ...{
        for (final id in raw)
          if (id is String && id.isNotEmpty && id.length <= 80) id,
      }.take(maxPantry),
    };
  } on FormatException {
    return defaultPantry;
  }
}

/// Products that are always at home: they are not bought for the plan.
/// Saved on the device only.
class PantryNotifier extends AsyncNotifier<Set<String>> {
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
  Future<Set<String>> build() async {
    final prefs = await SharedPreferences.getInstance();
    return parsePantry(await readSafe(prefs, _key, isPantryIntact));
  }

  /// Always writes a list: an empty one is a choice, not "nothing stored".
  Future<void> _save(Set<String> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(prefs, _key, jsonEncode(ids.toList()), intact: isPantryIntact);
    state = AsyncData(ids);
  }

  Future<void> add(String id) => _locked(() {
        final ids = {...?state.value};
        return ids.add(id) ? _save(ids) : Future.value();
      });

  Future<void> remove(String id) => _locked(() {
        final ids = {...?state.value};
        return ids.remove(id) ? _save(ids) : Future.value();
      });
}

final pantryProvider =
    AsyncNotifierProvider<PantryNotifier, Set<String>>(PantryNotifier.new);

/// The pantry for calculations: [defaultPantry] until the stored one is
/// loaded, and when it cannot be read.
final pantryIdsProvider = Provider<Set<String>>((ref) {
  return ref.watch(pantryProvider).value ?? defaultPantry;
});
