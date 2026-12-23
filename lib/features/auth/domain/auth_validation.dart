import 'auth.dart';

/// Checks done on the phone before anything is sent. The server checks again.
/// Each returns null when the value is fine, else the problem to show.

/// Returns the cleaned e-mail (trimmed, lower case), or null when it is not
/// a plausible address.
String? cleanEmail(String raw) {
  final e = raw.trim().toLowerCase();
  if (e.length < 5 || e.length > 254) return null;
  if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$').hasMatch(e)) return null;
  return e;
}

AuthProblem? emailProblem(String raw) =>
    cleanEmail(raw) == null ? AuthProblem.invalidEmail : null;

/// 8 to 128 characters with at least one letter and one digit.
AuthProblem? passwordProblem(String password) {
  if (password.length < 8 || password.length > 128) return AuthProblem.weakPassword;
  if (!RegExp(r'\p{L}', unicode: true).hasMatch(password)) return AuthProblem.weakPassword;
  if (!RegExp(r'\d').hasMatch(password)) return AuthProblem.weakPassword;
  return null;
}

AuthProblem? confirmProblem(String password, String again) =>
    password == again ? null : AuthProblem.passwordsDiffer;

/// The name is optional; when given it must be 1 to 30 characters.
String? cleanName(String? raw) {
  final n = raw?.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (n == null || n.isEmpty) return null;
  return n.length > 30 ? n.substring(0, 30).trim() : n;
}
