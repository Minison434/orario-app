import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sends a PNG picture to another app or keeps it in the gallery.
abstract class ImageSharer {
  Future<bool> share(Uint8List png, {required String name, String? text});

  Future<bool> save(Uint8List png, {required String name});
}

/// A file name without an extension that is safe everywhere (the native side adds `.png`).
String safeImageName(String name) {
  var safe = name
      .replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')
      .replaceAll(RegExp(r'_+'), '_')
      .replaceFirst(RegExp(r'^_'), '');
  if (safe.length > 60) safe = safe.substring(0, 60);
  safe = safe.replaceFirst(RegExp(r'_$'), '');
  return safe.isEmpty ? 'recipe' : safe;
}

/// Android: `ImageShare.kt` on the channel `orario/image`.
class ChannelImageSharer implements ImageSharer {
  static const _channel = MethodChannel('orario/image');

  @override
  Future<bool> share(Uint8List png, {required String name, String? text}) =>
      _send('share', png, {'name': safeImageName(name), 'text': text});

  @override
  Future<bool> save(Uint8List png, {required String name}) =>
      _send('save', png, {'name': safeImageName(name)});

  Future<bool> _send(String method, Uint8List png, Map<String, Object?> arguments) async {
    if (png.isEmpty) return false;
    try {
      return await _channel.invokeMethod<bool>(method, {'bytes': png, ...arguments}) ?? false;
    } on PlatformException {
      return false;
    } on MissingPluginException {
      return false;
    }
  }
}

class NoImageSharer implements ImageSharer {
  @override
  Future<bool> share(Uint8List png, {required String name, String? text}) async => false;

  @override
  Future<bool> save(Uint8List png, {required String name}) async => false;
}

final imageSharerProvider = Provider<ImageSharer>(
  (ref) => Platform.isAndroid ? ChannelImageSharer() : NoImageSharer(),
);
