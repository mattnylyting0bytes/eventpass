import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import '../support/fake_auth.dart';

void main() {
  group('restoreSession', () {
    test('returns the account that is still signed in', () async {
      final repo = FakeAuthRepository(
        restoredUser: const AppUser(uid: 'u1', email: 'matt@school.edu'),
      );
      final user = await AuthService(repo, session: repo).restoreSession();
      expect(user?.uid, 'u1');
      expect(user?.email, 'matt@school.edu');
      expect(repo.restoreCalls, 1);
    });

    test('returns null when nobody is signed in', () async {
      final repo = FakeAuthRepository();
      final user = await AuthService(repo, session: repo).restoreSession();
      expect(user, isNull);
      expect(repo.restoreCalls, 1);
    });

    test('returns null when the service has no session repository', () async {
      final repo = FakeAuthRepository(
        restoredUser: const AppUser(uid: 'u1', email: 'matt@school.edu'),
      );
      final user = await AuthService(repo).restoreSession();
      expect(user, isNull);
      expect(repo.restoreCalls, 0);
    });

    test('a failure is not swallowed', () {
      final repo = FakeAuthRepository(throwOnRestore: true);
      expect(
        () => AuthService(repo, session: repo).restoreSession(),
        throwsStateError,
      );
    });
  });
}