import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Keeps the screen from going dark while the person cooks (hands in flour).
abstract class ScreenAwake {
  Future<void> set(bool on);
}

/// Android and iOS: a small native handler on the channel `orario/screen`
/// (`MainActivity.kt` on Android) that sets or clears the "keep screen on" flag.
class ChannelScreenAwake implements ScreenAwake {
  static const _channel = MethodChannel('orario/screen');

  @override
  Future<void> set(bool on) async {
    try {
      await _channel.invokeMethod<void>('keepOn', on);
    } on PlatformException {
      // The screen may go dark; cooking still works.
    } on MissingPluginException {
      // No native part (a test or another platform).
    }
  }
}

class NoScreenAwake implements ScreenAwake {
  @override
  Future<void> set(bool on) async {}
}

final screenAwakeProvider = Provider<ScreenAwake>(
  (ref) => Platform.isAndroid || Platform.isIOS ? ChannelScreenAwake() : NoScreenAwake(),
);
