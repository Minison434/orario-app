/// The signed-in person. Without an account the app works as a guest.
class AuthUser {
  const AuthUser({
    required this.uid,
    this.email,
    this.displayName,
    this.photoUrl,
    this.emailVerified = false,
    this.usesGoogle = false,
  });

  final String uid;
  final String? email;
  final String? displayName;
  final String? photoUrl;
  final bool emailVerified;

  /// Signed in with Google (no password of our own).
  final bool usesGoogle;

  @override
  bool operator ==(Object other) =>
      other is AuthUser &&
      other.uid == uid &&
      other.email == email &&
      other.displayName == displayName &&
      other.photoUrl == photoUrl &&
      other.emailVerified == emailVerified &&
      other.usesGoogle == usesGoogle;

  @override
  int get hashCode => Object.hash(uid, email, displayName, photoUrl, emailVerified, usesGoogle);

  /// Name for display: the name, else the part of the e-mail before "@".
  String get shownName {
    final n = displayName?.trim();
    if (n != null && n.isNotEmpty) return n;
    final mail = email;
    if (mail != null && mail.contains('@')) return mail.split('@').first;
    return '';
  }
}

/// Why sign-in, sign-up or another account action did not work.
enum AuthProblem {
  invalidEmail,
  weakPassword,
  passwordsDiffer,
  emailInUse,
  wrongCredentials,
  userDisabled,
  tooManyRequests,
  network,
  cancelled,

  /// Sign-in is not set up in this build (no Firebase config).
  unavailable,

  /// Deleting needs a fresh sign-in first.
  requiresRecentLogin,
  unknown,
}

class AuthException implements Exception {
  const AuthException(this.problem);

  final AuthProblem problem;

  @override
  String toString() => 'AuthException(${problem.name})';
}

/// All account actions. The app talks to this interface only; the real one
/// uses Firebase, tests use a fake.
abstract class AuthRepository {
  /// False when this build has no sign-in (the app stays in guest mode).
  bool get isAvailable;

  AuthUser? get currentUser;

  /// The current user now and every change (sign-in, sign-out, profile).
  Stream<AuthUser?> userChanges();

  /// Creates an account with e-mail and password and signs in.
  Future<void> signUp({required String email, required String password, String? name});

  Future<void> signIn({required String email, required String password});

  Future<void> signInWithGoogle();

  Future<void> sendPasswordReset(String email);

  Future<void> sendEmailVerification();

  Future<void> signOut();

  /// Confirms it is really the owner right before a sensitive action. [password] is required for e-mail accounts; Google accounts sign in with Google again.
  Future<void> reauthenticate({String? password});

  /// Deletes the account for good (required by the app stores).
  Future<void> deleteAccount();
}

/// Used when Firebase is not configured: every action says "unavailable".
class UnavailableAuthRepository implements AuthRepository {
  const UnavailableAuthRepository();

  @override
  bool get isAvailable => false;

  @override
  AuthUser? get currentUser => null;

  @override
  Stream<AuthUser?> userChanges() => Stream.value(null);

  Never _no() => throw const AuthException(AuthProblem.unavailable);

  @override
  Future<void> signUp({required String email, required String password, String? name}) async => _no();

  @override
  Future<void> signIn({required String email, required String password}) async => _no();

  @override
  Future<void> signInWithGoogle() async => _no();

  @override
  Future<void> sendPasswordReset(String email) async => _no();

  @override
  Future<void> sendEmailVerification() async => _no();

  @override
  Future<void> signOut() async {}

  @override
  Future<void> reauthenticate({String? password}) async => _no();

  @override
  Future<void> deleteAccount() async => _no();
}
