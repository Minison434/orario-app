import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/location_providers.dart';

const _seenKey = 'location_prompt_seen_v1';

/// Whether to show the card that asks for the place: only in the real app, with
/// no place saved, until the person said "later".
class LocationCardNotifier extends AsyncNotifier<bool> {
  @override
  Future<bool> build() async {
    final enabled = ref.watch(locationPromptEnabledProvider);
    final place = await ref.watch(userLocationProvider.future);
    if (!enabled || place != null) return false;
    final prefs = await SharedPreferences.getInstance();
    return prefs.getBool(_seenKey) != true;
  }

  /// "Later": do not show the card again.
  Future<void> later() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_seenKey, true);
    state = const AsyncData(false);
  }
}

final locationCardProvider =
    AsyncNotifierProvider<LocationCardNotifier, bool>(LocationCardNotifier.new);
