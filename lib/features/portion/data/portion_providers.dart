import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';
import '../domain/portion_profile.dart';

const _portionKey = 'portion_profile_v1';

/// True only when the stored profile is a JSON object (nothing would be lost).
bool isPortionIntact(String raw) {
  try {
    return jsonDecode(raw) is Map<String, dynamic>;
  } catch (_) {
    return false;
  }
}

/// The portion profile of the user, saved on the device.
class PortionProfileNotifier extends AsyncNotifier<PortionProfile> {
  @override
  Future<PortionProfile> build() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = await readSafe(prefs, _portionKey, isPortionIntact);
    if (raw == null) return const PortionProfile();
    try {
      final json = jsonDecode(raw);
      if (json is Map<String, dynamic>) return PortionProfile.fromJson(json);
    } on FormatException {
      // Damaged data: start from the standard portions.
    }
    return const PortionProfile();
  }

  /// Sets the percent of one dish group and saves.
  Future<void> setPercent(DishGroup group, int percent) =>
      _save((state.value ?? const PortionProfile()).withPercent(group, percent));

  /// Back to the standard portions.
  Future<void> reset() async {
    state = const AsyncData(PortionProfile());
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(prefs, _portionKey, null);
  }

  Future<void> _save(PortionProfile profile) async {
    state = AsyncData(profile);
    final prefs = await SharedPreferences.getInstance();
    await writeSafe(prefs, _portionKey, jsonEncode(profile.toJson()), intact: isPortionIntact);
  }
}

final portionProfileProvider =
    AsyncNotifierProvider<PortionProfileNotifier, PortionProfile>(PortionProfileNotifier.new);
