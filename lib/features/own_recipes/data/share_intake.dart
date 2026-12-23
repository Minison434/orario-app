import 'dart:async';
import 'dart:io' show Platform;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/router/app_router.dart';
import '../../../core/router/route_params.dart';
import '../../legal/data/consent.dart';
import '../../legal/domain/legal_info.dart';
import '../../onboarding/data/onboarding.dart';
import '../domain/shared_link.dart';

/// Where text shared from other apps comes from (the Share menu).
abstract class ShareSource {
  /// Text that started the app (shared while it was closed); null when none.
  Future<String?> initialText();

  /// Text shared while the app is open.
  Stream<String> get texts;
}

/// Android: a small native handler in `MainActivity.kt` on the channel `orario/share`.
class ChannelShareSource implements ShareSource {
  ChannelShareSource() {
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'shared' && call.arguments is String) {
        _controller.add(call.arguments as String);
      }
    });
  }

  static const _channel = MethodChannel('orario/share');
  final _controller = StreamController<String>.broadcast();

  @override
  Future<String?> initialText() => _channel.invokeMethod<String>('getInitialText');

  @override
  Stream<String> get texts => _controller.stream;
}

/// Share menu works on Android only for now (iOS needs a Share Extension); tests switch it on.
final shareSourceProvider = Provider<ShareSource?>((ref) => Platform.isAndroid ? ChannelShareSource() : null);

/// The address that opens what was shared, or null for an empty text. A link with
/// only a few words around it is opened as a link, anything else as a recipe text.
String? shareTarget(String shared) {
  final text = shared.trim();
  if (text.isEmpty) return null;
  final at = text.indexOf('https://');
  final link = at < 0 ? null : cleanRouteUrl(extractWebUrl(text.substring(at)));
  if (link != null) {
    final rest = text.replaceFirst(link, '').trim();
    final lines = rest.split('\n').where((line) => line.trim().isNotEmpty).length;
    if (rest.length < 200 && lines < 3) {
      return Uri(path: '/add-recipe', queryParameters: {'url': link}).toString();
    }
  }
  return Uri(path: '/add-recipe', queryParameters: {'text': text}).toString();
}

/// Opens adding a recipe when a link or a text is shared into the app (the Share
/// menu). Nothing is downloaded or sent anywhere here.
class ShareIntake extends ConsumerStatefulWidget {
  const ShareIntake({super.key, required this.child});

  final Widget child;

  @override
  ConsumerState<ShareIntake> createState() => _ShareIntakeState();
}

class _ShareIntakeState extends ConsumerState<ShareIntake> {
  StreamSubscription<String>? _sub;
  GoRouter? _router;

  /// Shared before the documents and the first questions were passed: the latest one.
  String? _pending;
  Timer? _wait;

  /// The consent and welcome screens go to Today themselves, after saving the
  /// answer; an address opened before that would be wiped.
  static const _afterGate = Duration(milliseconds: 500);

  @override
  void initState() {
    super.initState();
    final source = ref.read(shareSourceProvider);
    if (source == null) return;
    final router = ref.read(routerProvider);
    router.routerDelegate.addListener(_onRoute);
    _router = router;
    source.initialText().then((t) => _handle(t ?? '')).catchError((Object _) {});
    _sub = source.texts.listen(_handle, onError: (Object _) {});
  }

  bool get _blocked =>
      (ref.read(consentRequiredProvider) && ref.read(consentProvider) != LegalInfo.documentsVersion) ||
      (ref.read(onboardingRequiredProvider) && !ref.read(onboardingDoneProvider));

  bool get _onToday => _router!.routerDelegate.currentConfiguration.uri.path == '/today';

  void _handle(String text) {
    final target = shareTarget(text);
    if (target == null || !mounted) return;
    _wait?.cancel();
    if (_blocked) {
      _pending = target;
      return;
    }
    _pending = null;
    _later(() => _open(target));
  }

  void _onRoute() {
    if (_pending == null || !mounted || _blocked || !_onToday) return;
    _wait?.cancel();
    _wait = Timer(_afterGate, () {
      final target = _pending;
      if (target == null || !mounted || _blocked || !_onToday) return;
      _pending = null;
      _open(target);
    });
  }

  /// On a cold start the router is not showing its first screen yet: wait one frame.
  void _later(VoidCallback run) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) run();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  /// The address of the screen on top.
  String _top() {
    final matches = _router!.routerDelegate.currentConfiguration;
    if (matches.matches.isEmpty) return '';
    final last = matches.last;
    return last is ImperativeRouteMatch ? last.matches.uri.toString() : matches.uri.toString();
  }

  void _open(String target) {
    if (_top() != target) _router!.push(target);
  }

  @override
  void dispose() {
    _wait?.cancel();
    _router?.routerDelegate.removeListener(_onRoute);
    _sub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
