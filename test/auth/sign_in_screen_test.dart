import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/screens/sign_in_screen.dart';
import '../support/fake_auth.dart';

class _SlowAuthRepository implements AuthRepository {
  final Completer<AppUser?> completer = Completer<AppUser?>();

  @override
  Future<AppUser?> signIn({required String email, required String password}) =>
      completer.future;

  @override
  Future<AppUser> signUp({required String email, required String password}) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<void> sendPasswordReset({required String email}) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<void> signOut() async {}
}

Future<void> _pump(
  WidgetTester tester,
  AuthRepository repo, {
  void Function(AppUser user)? onSignedIn,
}) {
  return tester.pumpWidget(MaterialApp(
    home: SignInScreen(
      auth: AuthService(repo),
      onSignedIn: onSignedIn ?? (_) {},
    ),
  ));
}

Future<void> _fillAndSubmit(
  WidgetTester tester, {
  required String email,
  required String password,
}) async {
  await tester.enterText(find.byKey(const Key('email')), email);
  await tester.enterText(find.byKey(const Key('password')), password);
  await tester.tap(find.byKey(const Key('signInButton')));
}

void main() {
  testWidgets('shows title, both fields, the button and the two links', (tester) async {
    await _pump(tester, FakeAuthRepository());
    expect(find.text('EventPass'), findsOneWidget);
    expect(find.byKey(const Key('email')), findsOneWidget);
    expect(find.byKey(const Key('password')), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.byKey(const Key('forgotPasswordLink')), findsOneWidget);
    expect(find.byKey(const Key('signUpLink')), findsOneWidget);
  });

  testWidgets('password field is obscured', (tester) async {
    await _pump(tester, FakeAuthRepository());
    final field = tester.widget<TextField>(find.byKey(const Key('password')));
    expect(field.obscureText, isTrue);
  });

  testWidgets('wrong credentials show an error', (tester) async {
    await _pump(tester, FakeAuthRepository());
    await _fillAndSubmit(tester, email: 'matt@school.edu', password: 'nope');
    await tester.pumpAndSettle();
    expect(find.text('Wrong email or password.'), findsOneWidget);
  });

  testWidgets('invalid input shows a validation error', (tester) async {
    await _pump(tester, FakeAuthRepository());
    await _fillAndSubmit(tester, email: 'bad', password: 'x');
    await tester.pumpAndSettle();
    expect(find.text('Enter a valid email and a password.'), findsOneWidget);
  });

  testWidgets('successful sign-in calls onSignedIn with the user', (tester) async {
    AppUser? signedIn;
    await _pump(tester, FakeAuthRepository(), onSignedIn: (u) => signedIn = u);
    await _fillAndSubmit(tester, email: 'matt@school.edu', password: 'correct-pass');
    await tester.pumpAndSettle();
    expect(signedIn?.uid, 'u1');
  });

  testWidgets('system failure shows a generic error', (tester) async {
    await _pump(tester, FakeAuthRepository(throwOnSignIn: true));
    await _fillAndSubmit(tester, email: 'matt@school.edu', password: 'correct-pass');
    await tester.pumpAndSettle();
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
  });

  testWidgets('button is disabled while signing in', (tester) async {
    final repo = _SlowAuthRepository();
    await _pump(tester, repo);
    await _fillAndSubmit(tester, email: 'matt@school.edu', password: 'correct-pass');
    await tester.pump();

    final button = tester.widget<FilledButton>(find.byKey(const Key('signInButton')));
    expect(button.onPressed, isNull);

    repo.completer.complete(null);
    await tester.pumpAndSettle();
    final after = tester.widget<FilledButton>(find.byKey(const Key('signInButton')));
    expect(after.onPressed, isNotNull);
  });

  testWidgets('the Create account link opens the sign-up screen', (tester) async {
    await _pump(tester, FakeAuthRepository());
    await tester.tap(find.byKey(const Key('signUpLink')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signUpButton')), findsOneWidget);
  });

  testWidgets('the Forgot password link opens the reset screen', (tester) async {
    await _pump(tester, FakeAuthRepository());
    await tester.tap(find.byKey(const Key('forgotPasswordLink')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('resetButton')), findsOneWidget);
  });
}