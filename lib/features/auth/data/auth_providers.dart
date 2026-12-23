import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/auth.dart';

/// The account actions. Guest mode (no sign-in) until the app start replaces
/// this with the Firebase one; tests replace it with a fake.
final Provider<AuthRepository> authRepositoryProvider =
    Provider<AuthRepository>((ref) => const UnavailableAuthRepository());

/// The signed-in person, or null for a guest. Updates on sign-in and sign-out.
final StreamProvider<AuthUser?> authUserProvider = StreamProvider<AuthUser?>(
  (ref) => ref.watch(authRepositoryProvider).userChanges(),
);
