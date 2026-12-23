import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _doneKey = 'onboarding_done_v1';

// The documents version key of the consent feature (a person who accepted the documents before
// is not new to the app).
const _legalKey = 'legal_accepted_version';

/// Whether the app shows the first-run questions at all. True only in the real app, so tests
/// are not stopped by them.
final Provider<bool> onboardingRequiredProvider = Provider<bool>((ref) => false);

/// Whether the questions were already answered or skipped (read before the app starts).
final Provider<bool> initialOnboardingDoneProvider = Provider<bool>((ref) => true);

class OnboardingNotifier extends Notifier<bool> {
  @override
  bool build() => ref.read(initialOnboardingDoneProvider);

  /// Remembers that the questions are over, answered or skipped.
  Future<void> finish() async {
    state = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_doneKey, true);
  }
}

final NotifierProvider<OnboardingNotifier, bool> onboardingDoneProvider =
    NotifierProvider<OnboardingNotifier, bool>(OnboardingNotifier.new);

/// Reads the state for the start-up. A person who used the app before (accepted its documents)
/// does not get the questions; the answer is remembered for them.
Future<bool> loadOnboardingDone() async {
  final prefs = await SharedPreferences.getInstance();
  final flag = prefs.getBool(_doneKey);
  if (flag != null) return flag;
  if (prefs.containsKey(_legalKey)) {
    await prefs.setBool(_doneKey, true);
    return true;
  }
  return false;
}
