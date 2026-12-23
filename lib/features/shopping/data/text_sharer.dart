import 'dart:io' show Platform;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Sends a piece of text out of the app (the shopping list) to another app.
abstract class TextSharer {
  /// Returns true when the system Share sheet was opened, false when the text
  /// was only copied to the clipboard (the person pastes it themselves).
  Future<bool> share(String text);
}

/// Android: a small native handler in `MainActivity.kt` on the channel `orario/share`.
class ChannelTextSharer implements TextSharer {
  static const _channel = MethodChannel('orario/share');

  @override
  Future<bool> share(String text) async {
    await _channel.invokeMethod<void>('shareText', text);
    return true;
  }
}

/// Other platforms for now (iOS needs its own native part): copy to the clipboard.
class ClipboardTextSharer implements TextSharer {
  @override
  Future<bool> share(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    return false;
  }
}

final textSharerProvider =
    Provider<TextSharer>((ref) => Platform.isAndroid ? ChannelTextSharer() : ClipboardTextSharer());
