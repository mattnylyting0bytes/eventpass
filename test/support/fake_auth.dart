import 'dart:async';

import 'package:eventpass/auth/auth.dart';

class FakeAuthRepository implements AuthRepository, SessionRepository {
  FakeAuthRepository({
    this.throwOnSignIn = false,
    this.throwOnSignOut = false,
    this.throwOnSignUp = false,
    this.throwOnReset = false,
    this.throwOnRestore = false,
    this.restoredUser,
    this.restoreGate,
  });

  final bool throwOnSignIn;
  final bool throwOnSignOut;
  final bool throwOnSignUp;
  final bool throwOnReset;
  final bool throwOnRestore;

  /// The account that is "still signed in" from an earlier run.
  final AppUser? restoredUser;

  /// When given, the session check waits until this completes.
  final Completer<AppUser?>? restoreGate;

  int signInCalls = 0;
  int signUpCalls = 0;
  int resetCalls = 0;
  int restoreCalls = 0;
  String? lastResetEmail;

  /// Emails that already have an account.
  final Set<String> existingEmails = {'matt@school.edu'};

  /// A password the fake "server" refuses as too weak.
  static const String serverRefusedPassword = 'server-says-weak';

  @override
  Future<AppUser?> signIn({
    required String email,
    required String password,
  }) async {
    signInCalls++;
    if (throwOnSignIn) throw StateError('network down');
    if (email == 'matt@school.edu' && password == 'correct-pass') {
      return AppUser(uid: 'u1', email: email);
    }
    return null;
  }

  @override
  Future<AppUser> signUp({
    required String email,
    required String password,
  }) async {
    signUpCalls++;
    if (throwOnSignUp) throw StateError('network down');
    if (existingEmails.contains(email)) throw const EmailInUseException();
    if (password == serverRefusedPassword) throw const WeakPasswordException();
    existingEmails.add(email);
    return AppUser(uid: 'new1', email: email);
  }

  @override
  Future<void> sendPasswordReset({required String email}) async {
    resetCalls++;
    lastResetEmail = email;
    if (throwOnReset) throw StateError('network down');
  }

  @override
  Future<AppUser?> currentUser() async {
    restoreCalls++;
    if (throwOnRestore) throw StateError('network down');
    final gate = restoreGate;
    if (gate != null) return gate.future;
    return restoredUser;
  }

  @override
  Future<void> signOut() async {
    if (throwOnSignOut) throw StateError('network down');
  }
}