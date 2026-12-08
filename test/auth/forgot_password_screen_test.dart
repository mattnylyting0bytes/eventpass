import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/screens/forgot_password_screen.dart';
import '../support/fake_auth.dart';

class _SlowResetRepository implements AuthRepository {
  final Completer<void> completer = Completer<void>();
  int calls = 0;

  @override
  Future<AppUser?> signIn({required String email, required String password}) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<AppUser> signUp({required String email, required String password}) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<void> sendPasswordReset({required String email}) {
    calls++;
    return completer.future;
  }

  @override
  Future<void> signOut() async {}
}

const Key _email = Key('resetEmail');
const Key _button = Key('resetButton');
const Key _message = Key('resetMessage');
const String _sentText = 'If that email has an account, we sent a reset link.';

Future<void> _pump(WidgetTester tester, AuthRepository repo) => tester.pumpWidget(
      MaterialApp(home: ForgotPasswordScreen(auth: AuthService(repo))),
    );

Future<void> _send(WidgetTester tester, String email) async {
  await tester.enterText(find.byKey(_email), email);
  await tester.tap(find.byKey(_button));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the email field and the button', (tester) async {
    await _pump(tester, FakeAuthRepository());
    expect(find.byKey(_email), findsOneWidget);
    expect(find.text('Send reset link'), findsOneWidget);
    expect(find.byKey(_message), findsNothing);
  });

  testWidgets('a valid email sends the request and shows the neutral message', (tester) async {
    final repo = FakeAuthRepository();
    await _pump(tester, repo);
    await _send(tester, 'matt@school.edu');
    expect(repo.lastResetEmail, 'matt@school.edu');
    expect(find.text(_sentText), findsOneWidget);
  });

  testWidgets('an email with no account gets the same message', (tester) async {
    await _pump(tester, FakeAuthRepository());
    await _send(tester, 'nobody@school.edu');
    expect(find.text(_sentText), findsOneWidget);
  });

  testWidgets('a bad email shows a message and sends nothing', (tester) async {
    final repo = FakeAuthRepository();
    await _pump(tester, repo);
    await _send(tester, 'bad');
    expect(find.text('Enter a valid email address.'), findsOneWidget);
    expect(repo.resetCalls, 0);
  });

  testWidgets('a system failure shows a generic error', (tester) async {
    await _pump(tester, FakeAuthRepository(throwOnReset: true));
    await _send(tester, 'matt@school.edu');
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    expect(find.text(_sentText), findsNothing);
  });

  testWidgets('the button is disabled while sending and only one request is made', (tester) async {
    final repo = _SlowResetRepository();
    await _pump(tester, repo);
    await tester.enterText(find.byKey(_email), 'matt@school.edu');
    await tester.tap(find.byKey(_button));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byKey(_button)).onPressed, isNull);
    await tester.tap(find.byKey(_button), warnIfMissed: false);
    await tester.pump();
    expect(repo.calls, 1);

    repo.completer.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(find.byKey(_button)).onPressed, isNotNull);
    expect(find.text(_sentText), findsOneWidget);
  });
}