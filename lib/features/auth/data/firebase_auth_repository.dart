import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart' as fb;
import 'package:google_sign_in/google_sign_in.dart';

import '../domain/auth.dart';
import '../domain/auth_validation.dart';

/// Real sign-in with Firebase Authentication and Google. Passwords go only
/// to Firebase over HTTPS; the app never stores or logs them.
class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({fb.FirebaseAuth? auth}) : _auth = auth ?? fb.FirebaseAuth.instance;

  final fb.FirebaseAuth _auth;
  bool _googleReady = false;

  @override
  bool get isAvailable => true;

  @override
  AuthUser? get currentUser => _map(_auth.currentUser);

  @override
  Stream<AuthUser?> userChanges() => _auth.userChanges().map(_map);

  static AuthUser? _map(fb.User? u) => u == null
      ? null
      : AuthUser(
          uid: u.uid,
          email: u.email,
          displayName: u.displayName,
          photoUrl: u.photoURL,
          emailVerified: u.emailVerified,
          usesGoogle: u.providerData.any((p) => p.providerId == 'google.com'),
        );

  /// Runs [action] and turns library errors into [AuthException].
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on fb.FirebaseAuthException catch (e) {
      throw AuthException(problemForCode(e.code));
    } on GoogleSignInException catch (e) {
      throw AuthException(
        e.code == GoogleSignInExceptionCode.canceled ? AuthProblem.cancelled : AuthProblem.unknown,
      );
    } on AuthException {
      rethrow;
    } catch (_) {
      throw const AuthException(AuthProblem.unknown);
    }
  }

  @override
  Future<void> signUp({required String email, required String password, String? name}) =>
      _guard(() async {
        final mail = cleanEmail(email);
        if (mail == null) throw const AuthException(AuthProblem.invalidEmail);
        final problem = passwordProblem(password);
        if (problem != null) throw AuthException(problem);
        final cred = await _auth.createUserWithEmailAndPassword(email: mail, password: password);
        final shown = cleanName(name);
        if (shown != null) await cred.user?.updateDisplayName(shown);
        await cred.user?.sendEmailVerification();
      });

  @override
  Future<void> signIn({required String email, required String password}) => _guard(() async {
        final mail = cleanEmail(email);
        if (mail == null) throw const AuthException(AuthProblem.invalidEmail);
        await _auth.signInWithEmailAndPassword(email: mail, password: password);
      });

  /// Asks Google for an account and returns its id token.
  Future<String> _googleIdToken() async {
    if (!_googleReady) {
      // The web client id comes from google-services.json (default_web_client_id).
      await GoogleSignIn.instance.initialize();
      _googleReady = true;
    }
    final account = await GoogleSignIn.instance.authenticate();
    final idToken = account.authentication.idToken;
    if (idToken == null) throw const AuthException(AuthProblem.unknown);
    return idToken;
  }

  @override
  Future<void> signInWithGoogle() => _guard(() async {
        final idToken = await _googleIdToken();
        await _auth.signInWithCredential(fb.GoogleAuthProvider.credential(idToken: idToken));
      });

  @override
  Future<void> sendPasswordReset(String email) => _guard(() async {
        final mail = cleanEmail(email);
        if (mail == null) throw const AuthException(AuthProblem.invalidEmail);
        await _auth.sendPasswordResetEmail(email: mail);
      });

  @override
  Future<void> sendEmailVerification() => _guard(() async {
        await _auth.currentUser?.sendEmailVerification();
      });

  @override
  Future<void> signOut() => _guard(() async {
        await _auth.signOut();
        if (_googleReady) await GoogleSignIn.instance.signOut();
      });

  @override
  Future<void> reauthenticate({String? password}) => _guard(() async {
        final user = _auth.currentUser;
        if (user == null) throw const AuthException(AuthProblem.requiresRecentLogin);
        if (user.providerData.any((p) => p.providerId == 'google.com')) {
          final idToken = await _googleIdToken();
          await user.reauthenticateWithCredential(fb.GoogleAuthProvider.credential(idToken: idToken));
          return;
        }
        final email = user.email;
        if (email == null || password == null || password.isEmpty) {
          throw const AuthException(AuthProblem.wrongCredentials);
        }
        await user.reauthenticateWithCredential(
          fb.EmailAuthProvider.credential(email: email, password: password),
        );
      });

  @override
  Future<void> deleteAccount() => _guard(() async {
        await _auth.currentUser?.delete();
        if (_googleReady) await GoogleSignIn.instance.signOut();
      });
}

/// Maps Firebase error codes to our problems. A wrong password and an
/// unknown e-mail give the same message, so nobody can probe which e-mails
/// have accounts.
AuthProblem problemForCode(String code) => switch (code) {
      'invalid-email' => AuthProblem.invalidEmail,
      'weak-password' => AuthProblem.weakPassword,
      'email-already-in-use' => AuthProblem.emailInUse,
      'user-not-found' ||
      'wrong-password' ||
      'invalid-credential' ||
      'invalid-login-credentials' =>
        AuthProblem.wrongCredentials,
      'user-disabled' => AuthProblem.userDisabled,
      'too-many-requests' => AuthProblem.tooManyRequests,
      'network-request-failed' => AuthProblem.network,
      'requires-recent-login' => AuthProblem.requiresRecentLogin,
      'user-mismatch' => AuthProblem.wrongCredentials,
      'popup-closed-by-user' || 'cancelled-popup-request' => AuthProblem.cancelled,
      _ => AuthProblem.unknown,
    };
