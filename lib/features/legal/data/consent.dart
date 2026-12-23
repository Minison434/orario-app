import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/legal_info.dart';

const _versionKey = 'legal_accepted_version';
const _dateKey = 'legal_accepted_at';

/// The documents version read from the device before the app starts
/// (overridden in bootstrap). Null: the person has not accepted anything yet.
final Provider<String?> initialConsentProvider = Provider<String?>((ref) => null);

/// Whether the app asks for the documents at all. True only in the real app,
/// so tests are not stopped by the consent screen.
final Provider<bool> consentRequiredProvider = Provider<bool>((ref) => false);

/// The documents version the person accepted on this device.
class ConsentNotifier extends Notifier<String?> {
  @override
  String? build() => ref.read(initialConsentProvider);

  /// True when the accepted version is the current one.
  bool get isCurrent => state == LegalInfo.documentsVersion;

  /// Remembers the current version and the moment of acceptance.
  Future<void> accept({DateTime? now}) async {
    state = LegalInfo.documentsVersion;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_versionKey, LegalInfo.documentsVersion);
    await prefs.setString(_dateKey, (now ?? DateTime.now()).toUtc().toIso8601String());
  }
}

final NotifierProvider<ConsentNotifier, String?> consentProvider =
    NotifierProvider<ConsentNotifier, String?>(ConsentNotifier.new);

/// Reads the accepted version for the start-up (before the first frame).
Future<String?> loadAcceptedVersion() async {
  final prefs = await SharedPreferences.getInstance();
  return prefs.getString(_versionKey);
}
