import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth_service.dart';
import '../support/fake_auth.dart';

void main() {
  late FakeAuthRepository repo;
  late AuthService service;

  setUp(() {
    repo = FakeAuthRepository();
    service = AuthService(repo);
  });

  group('signIn', () {
    test('correct credentials return success with the user', () async {
      final r = await service.signIn(email: 'matt@school.edu', password: 'correct-pass');
      expect(r.status, SignInStatus.success);
      expect(r.user?.uid, 'u1');
    });

    test('email is trimmed before signing in', () async {
      final r = await service.signIn(email: '  matt@school.edu ', password: 'correct-pass');
      expect(r.status, SignInStatus.success);
    });

    test('wrong password returns wrongCredentials', () async {
      final r = await service.signIn(email: 'matt@school.edu', password: 'nope');
      expect(r.status, SignInStatus.wrongCredentials);
      expect(r.user, isNull);
    });

    test('badly formatted email returns invalidInput and skips the repository', () async {
      final r = await service.signIn(email: 'not-an-email', password: 'x');
      expect(r.status, SignInStatus.invalidInput);
      expect(repo.signInCalls, 0);
    });

    test('empty password returns invalidInput and skips the repository', () async {
      final r = await service.signIn(email: 'matt@school.edu', password: '');
      expect(r.status, SignInStatus.invalidInput);
      expect(repo.signInCalls, 0);
    });

    test('repository failure is not swallowed', () {
      final failing = AuthService(FakeAuthRepository(throwOnSignIn: true));
      expect(
        () => failing.signIn(email: 'matt@school.edu', password: 'correct-pass'),
        throwsStateError,
      );
    });
  });

  group('signUp', () {
    const goodPassword = 'longenough1';

    test('valid input creates the account and returns the user', () async {
      final r = await service.signUp(
        email: 'new@school.edu',
        password: goodPassword,
        confirmPassword: goodPassword,
      );
      expect(r.status, SignUpStatus.success);
      expect(r.user?.email, 'new@school.edu');
      expect(repo.signUpCalls, 1);
    });

    test('the email is trimmed before signing up', () async {
      final r = await service.signUp(
        email: '  new@school.edu ',
        password: goodPassword,
        confirmPassword: goodPassword,
      );
      expect(r.status, SignUpStatus.success);
      expect(r.user?.email, 'new@school.edu');
    });

    test('a bad email is refused and the repository is not called', () async {
      for (final bad in ['', 'abc', 'a@b', '${'a' * 250}@school.edu']) {
        final r = await service.signUp(
          email: bad,
          password: goodPassword,
          confirmPassword: goodPassword,
        );
        expect(r.status, SignUpStatus.invalidEmail, reason: bad);
      }
      expect(repo.signUpCalls, 0);
    });

    test('a password under 8 characters is refused, exactly 8 is accepted', () async {
      final short = await service.signUp(
        email: 'new@school.edu',
        password: '1234567',
        confirmPassword: '1234567',
      );
      expect(short.status, SignUpStatus.weakPassword);
      expect(repo.signUpCalls, 0);

      final exact = await service.signUp(
        email: 'new@school.edu',
        password: '12345678',
        confirmPassword: '12345678',
      );
      expect(exact.status, SignUpStatus.success);
    });

    test('a password over 128 characters is refused, exactly 128 is accepted', () async {
      final long = 'a' * 129;
      final tooLong = await service.signUp(
        email: 'new@school.edu',
        password: long,
        confirmPassword: long,
      );
      expect(tooLong.status, SignUpStatus.weakPassword);
      expect(repo.signUpCalls, 0);

      final max = 'a' * 128;
      final ok = await service.signUp(
        email: 'new@school.edu',
        password: max,
        confirmPassword: max,
      );
      expect(ok.status, SignUpStatus.success);
    });

    test('a password of only spaces is refused', () async {
      final r = await service.signUp(
        email: 'new@school.edu',
        password: ' ' * 10,
        confirmPassword: ' ' * 10,
      );
      expect(r.status, SignUpStatus.weakPassword);
      expect(repo.signUpCalls, 0);
    });

    test('passwords that do not match are refused', () async {
      final r = await service.signUp(
        email: 'new@school.edu',
        password: goodPassword,
        confirmPassword: 'different-pass',
      );
      expect(r.status, SignUpStatus.passwordMismatch);
      expect(repo.signUpCalls, 0);
    });

    test('an email that already has an account gives emailInUse', () async {
      final r = await service.signUp(
        email: 'matt@school.edu',
        password: goodPassword,
        confirmPassword: goodPassword,
      );
      expect(r.status, SignUpStatus.emailInUse);
      expect(r.user, isNull);
    });

    test('a password the server refuses gives weakPassword', () async {
      final r = await service.signUp(
        email: 'new@school.edu',
        password: FakeAuthRepository.serverRefusedPassword,
        confirmPassword: FakeAuthRepository.serverRefusedPassword,
      );
      expect(r.status, SignUpStatus.weakPassword);
    });

    test('a repository failure is not swallowed', () {
      final failing = AuthService(FakeAuthRepository(throwOnSignUp: true));
      expect(
        () => failing.signUp(
          email: 'new@school.edu',
          password: goodPassword,
          confirmPassword: goodPassword,
        ),
        throwsStateError,
      );
    });
  });

  group('requestPasswordReset', () {
    test('a valid email is sent, trimmed', () async {
      final status = await service.requestPasswordReset('  new@school.edu ');
      expect(status, PasswordResetStatus.sent);
      expect(repo.resetCalls, 1);
      expect(repo.lastResetEmail, 'new@school.edu');
    });

    test('a bad email is refused and nothing is sent', () async {
      final status = await service.requestPasswordReset('not-an-email');
      expect(status, PasswordResetStatus.invalidEmail);
      expect(repo.resetCalls, 0);
    });

    test('a repository failure is not swallowed', () {
      final failing = AuthService(FakeAuthRepository(throwOnReset: true));
      expect(() => failing.requestPasswordReset('new@school.edu'), throwsStateError);
    });
  });
}