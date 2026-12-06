import 'auth.dart';

enum SignInStatus { success, invalidInput, wrongCredentials }

class SignInResult {
  const SignInResult(this.status, [this.user]);
  final SignInStatus status;
  final AppUser? user;
}

enum SignUpStatus {
  success,
  invalidEmail,
  weakPassword,
  passwordMismatch,
  emailInUse,
}

class SignUpResult {
  const SignUpResult(this.status, [this.user]);
  final SignUpStatus status;
  final AppUser? user;
}

enum PasswordResetStatus { sent, invalidEmail }

const int minPasswordLength = 8;
const int maxPasswordLength = 128;
const int _maxEmailLength = 254;

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

bool _isValidEmail(String email) =>
    email.length <= _maxEmailLength && _emailPattern.hasMatch(email);

class AuthService {
  const AuthService(this._auth, {SessionRepository? session})
      : _session = session;

  final AuthRepository _auth;
  final SessionRepository? _session;

  Future<SignInResult> signIn({
    required String email,
    required String password,
  }) async {
    final cleanEmail = email.trim();
    if (!_emailPattern.hasMatch(cleanEmail) || password.isEmpty) {
      return const SignInResult(SignInStatus.invalidInput);
    }
    final user = await _auth.signIn(email: cleanEmail, password: password);
    if (user == null) return const SignInResult(SignInStatus.wrongCredentials);
    return SignInResult(SignInStatus.success, user);
  }

  /// Creates a student account. Every problem with the input is a status,
  /// so the repository is only called with input that passed the checks.
  Future<SignUpResult> signUp({
    required String email,
    required String password,
    required String confirmPassword,
  }) async {
    final cleanEmail = email.trim();
    if (!_isValidEmail(cleanEmail)) {
      return const SignUpResult(SignUpStatus.invalidEmail);
    }
    if (password.length < minPasswordLength ||
        password.length > maxPasswordLength ||
        password.trim().isEmpty) {
      return const SignUpResult(SignUpStatus.weakPassword);
    }
    if (password != confirmPassword) {
      return const SignUpResult(SignUpStatus.passwordMismatch);
    }
    try {
      final user = await _auth.signUp(email: cleanEmail, password: password);
      return SignUpResult(SignUpStatus.success, user);
    } on EmailInUseException {
      return const SignUpResult(SignUpStatus.emailInUse);
    } on WeakPasswordException {
      return const SignUpResult(SignUpStatus.weakPassword);
    }
  }

  /// Asks for a password reset email. "Sent" does not mean an account exists.
  Future<PasswordResetStatus> requestPasswordReset(String email) async {
    final cleanEmail = email.trim();
    if (!_isValidEmail(cleanEmail)) return PasswordResetStatus.invalidEmail;
    await _auth.sendPasswordReset(email: cleanEmail);
    return PasswordResetStatus.sent;
  }

  /// The account that is still signed in from an earlier run, or null.
  /// Always null when no session repository was given.
  Future<AppUser?> restoreSession() async {
    final session = _session;
    if (session == null) return null;
    return session.currentUser();
  }

  Future<void> signOut() => _auth.signOut();
}