class AppUser {
  const AppUser({required this.uid, required this.email});
  final String uid;
  final String email;
}

/// Thrown by [AuthRepository.signUp] when the email already has an account.
class EmailInUseException implements Exception {
  const EmailInUseException();
}

/// Thrown by [AuthRepository.signUp] when the server refuses the password as too weak.
class WeakPasswordException implements Exception {
  const WeakPasswordException();
}

abstract interface class AuthRepository {
  /// Returns null when the credentials are wrong.
  Future<AppUser?> signIn({required String email, required String password});

  /// Creates an account and signs it in.
  /// Throws [EmailInUseException] or [WeakPasswordException].
  Future<AppUser> signUp({required String email, required String password});

  /// Sends a password reset email. Completes normally even when no account
  /// has this email, so the answer never reveals who has an account.
  Future<void> sendPasswordReset({required String email});

  Future<void> signOut();
}

/// Finds the account that is still signed in from an earlier run, if any.
abstract interface class SessionRepository {
  Future<AppUser?> currentUser();
}