import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/router/app_router.dart';
import 'widget_snapshot.dart';

/// The native side of the home-screen widget.
abstract class WidgetBridge {
  /// Redraws the widgets from the stored snapshot.
  Future<void> update();

  /// True once after the app was opened from the widget.
  Future<bool> takeOpenShopping();
}

/// Android: `MainActivity.kt` on the channel `orario/share`. Only calls from
/// Dart: the method call handler of this channel belongs to the share intake.
class ChannelWidgetBridge implements WidgetBridge {
  static const _channel = MethodChannel('orario/share');

  @override
  Future<void> update() => _channel.invokeMethod<void>('updateShoppingWidget');

  @override
  Future<bool> takeOpenShopping() async =>
      await _channel.invokeMethod<bool>('takeOpenShopping') ?? false;
}

/// The widget exists on Android only; tests override this.
final widgetBridgeProvider =
    Provider<WidgetBridge?>((ref) => Platform.isAndroid ? ChannelWidgetBridge() : null);

/// Keeps the widget up to date and opens the Shopping screen on a widget tap.
class ShoppingWidgetSync extends ConsumerStatefulWidget {
  const ShoppingWidgetSync({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ShoppingWidgetSync> createState() => _ShoppingWidgetSyncState();
}

class _ShoppingWidgetSyncState extends ConsumerState<ShoppingWidgetSync> {
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    final bridge = ref.read(widgetBridgeProvider);
    if (bridge == null) return;
    final writer = ShoppingWidgetWriter(bridge.update);
    ref.listenManual<ShoppingWidgetState>(
      widgetStateProvider,
      (_, next) => writer.apply(next),
      fireImmediately: true,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _takeOpen(bridge));
    _lifecycle = AppLifecycleListener(onResume: () => _takeOpen(bridge));
  }

  Future<void> _takeOpen(WidgetBridge bridge) async {
    try {
      if (!await bridge.takeOpenShopping() || !mounted) return;
    } catch (_) {
      return;
    }
    // On a cold start the router is not showing its first screen yet: wait one frame.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = ref.read(routerProvider);
      final open = router.routerDelegate.currentConfiguration;
      // A half-filled recipe or a dish being cooked is worth more than the list.
      if (open.isNotEmpty && RegExp(r'^/(own-recipe|add-recipe|cook)').hasMatch(open.last.matchedLocation)) return;
      router.go('/shopping');
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
