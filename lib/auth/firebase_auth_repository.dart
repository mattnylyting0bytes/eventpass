import 'package:firebase_auth/firebase_auth.dart';
import 'package:eventpass/auth/auth.dart';

class FirebaseAuthRepository implements AuthRepository, SessionRepository {
  const FirebaseAuthRepository(this._auth);
  final FirebaseAuth _auth;

  static const Set<String> _wrongCredentialCodes = {
    'invalid-credential',
    'user-not-found',
    'wrong-password',
    'invalid-email',
  };

  static const Duration _sessionTimeout = Duration(seconds: 10);

  @override
  Future<AppUser?> signIn({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user;
      if (user == null) throw StateError('Signed in but no user was returned');
      return AppUser(uid: user.uid, email: user.email ?? email);
    } on FirebaseAuthException catch (e) {
      if (_wrongCredentialCodes.contains(e.code)) return null;
      rethrow;
    }
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
  }) async {
    try {
      final cred = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      final user = cred.user;
      if (user == null) {
        throw StateError('Account created but no user was returned');
      }
      return AppUser(uid: user.uid, email: user.email ?? email);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'email-already-in-use') throw const EmailInUseException();
      if (e.code == 'weak-password') throw const WeakPasswordException();
      rethrow;
    }
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      // Do not reveal whether an account exists.
      if (e.code == 'user-not-found') return;
      rethrow;
    }
  }

  /// Waits for Firebase's first signed-in state, which comes after it has
  /// loaded the saved account. An account without an email is not an
  /// EventPass account, so it counts as signed out.
  @override
  Future<AppUser?> currentUser() async {
    final user = await _auth.authStateChanges().first.timeout(_sessionTimeout);
    final email = user?.email;
    if (user == null || email == null) return null;
    return AppUser(uid: user.uid, email: email);
  }

  @override
  Future<void> signOut() => _auth.signOut();
}