import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Whether the picture can be saved to the gallery on this device.
final canSaveImageProvider = FutureProvider<bool>((ref) async {
  if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) return false;
  try {
    return await const MethodChannel('orario/image').invokeMethod<bool>('canSave') ?? false;
  } on MissingPluginException {
    // The native method is not there yet: saving itself reports a failure.
    return true;
  } on PlatformException {
    return false;
  }
});
