import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/storage/safe_prefs.dart';

const _themeKey = 'theme_mode_v1';

/// Current theme mode, saved on the device as ThemeMode.name.
class ThemeModeNotifier extends Notifier<ThemeMode> {
  // Set when the person picks a mode: a late load must not override it.
  bool _chosen = false;

  @override
  ThemeMode build() {
    unawaited(_load());
    return ThemeMode.system;
  }

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!ref.mounted || _chosen) return;
      final name = prefs.getString(_themeKey);
      for (final mode in ThemeMode.values) {
        if (mode.name == name) {
          state = mode;
          return;
        }
      }
    } catch (_) {
      // No storage (for example in tests): keep the system mode.
    }
  }

  void set(ThemeMode mode) {
    _chosen = true;
    state = mode;
    unawaited(_persist(mode));
  }

  Future<void> _persist(ThemeMode mode) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await checkWrite(_themeKey, prefs.setString(_themeKey, mode.name));
    } catch (_) {
      // The mode is already on screen; a failed save is ignored.
    }
  }
}

final themeModeProvider =
    NotifierProvider<ThemeModeNotifier, ThemeMode>(ThemeModeNotifier.new);
