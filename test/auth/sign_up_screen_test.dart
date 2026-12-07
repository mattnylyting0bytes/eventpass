import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/screens/sign_in_screen.dart';
import 'package:eventpass/auth/screens/sign_up_screen.dart';
import '../support/fake_auth.dart';

class _SlowSignUpRepository implements AuthRepository {
  final Completer<AppUser> completer = Completer<AppUser>();
  int calls = 0;

  @override
  Future<AppUser?> signIn({required String email, required String password}) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<AppUser> signUp({required String email, required String password}) {
    calls++;
    return completer.future;
  }

  @override
  Future<void> sendPasswordReset({required String email}) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<void> signOut() async {}
}

/// Pretends to be the app: shows the sign-in screen until someone signs in.
class _Host extends StatefulWidget {
  const _Host(this.repo);
  final AuthRepository repo;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  AppUser? _user;

  @override
  Widget build(BuildContext context) {
    final user = _user;
    return MaterialApp(
      home: user == null
          ? SignInScreen(
              auth: AuthService(widget.repo),
              onSignedIn: (u) => setState(() => _user = u),
            )
          : Scaffold(body: Text('Welcome, ${user.email}')),
    );
  }
}

const Key _email = Key('signUpEmail');
const Key _password = Key('signUpPassword');
const Key _confirm = Key('signUpConfirm');
const Key _button = Key('signUpButton');
const Key _error = Key('signUpError');

/// Opens the sign-up screen on top of another page, as the app does.
Future<void> _open(
  WidgetTester tester,
  AuthRepository repo, {
  void Function(AppUser user)? onSignedIn,
}) async {
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Builder(
        builder: (context) => FilledButton(
          key: const Key('open'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => SignUpScreen(
                auth: AuthService(repo),
                onSignedIn: onSignedIn ?? (_) {},
              ),
            ),
          ),
          child: const Text('open'),
        ),
      ),
    ),
  ));
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
}

Future<void> _fill(
  WidgetTester tester, {
  String email = 'new@school.edu',
  String password = 'longenough1',
  String? confirm,
}) async {
  await tester.enterText(find.byKey(_email), email);
  await tester.enterText(find.byKey(_password), password);
  await tester.enterText(find.byKey(_confirm), confirm ?? password);
}

Future<void> _submit(WidgetTester tester) async {
  await tester.tap(find.byKey(_button));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the three fields and the button', (tester) async {
    await _open(tester, FakeAuthRepository());
    expect(find.byKey(_email), findsOneWidget);
    expect(find.byKey(_password), findsOneWidget);
    expect(find.byKey(_confirm), findsOneWidget);
    expect(find.text('Sign up'), findsOneWidget);
  });

  testWidgets('both password fields are obscured', (tester) async {
    await _open(tester, FakeAuthRepository());
    expect(tester.widget<TextField>(find.byKey(_password)).obscureText, isTrue);
    expect(tester.widget<TextField>(find.byKey(_confirm)).obscureText, isTrue);
  });

  testWidgets('valid input signs up, calls onSignedIn and closes the screen', (tester) async {
    AppUser? signedIn;
    await _open(tester, FakeAuthRepository(), onSignedIn: (u) => signedIn = u);
    await _fill(tester);
    await _submit(tester);
    expect(signedIn?.email, 'new@school.edu');
    expect(find.byKey(_button), findsNothing);
    expect(find.byKey(const Key('open')), findsOneWidget);
  });

  testWidgets('a bad email shows a message', (tester) async {
    await _open(tester, FakeAuthRepository());
    await _fill(tester, email: 'bad');
    await _submit(tester);
    expect(find.text('Enter a valid email address.'), findsOneWidget);
  });

  testWidgets('a short password shows a message', (tester) async {
    await _open(tester, FakeAuthRepository());
    await _fill(tester, password: '1234567');
    await _submit(tester);
    expect(find.text('Use a password of 8 to 128 characters.'), findsOneWidget);
  });

  testWidgets('passwords that do not match show a message', (tester) async {
    await _open(tester, FakeAuthRepository());
    await _fill(tester, confirm: 'something-else');
    await _submit(tester);
    expect(find.text('The passwords do not match.'), findsOneWidget);
  });

  testWidgets('an email that already has an account shows a message', (tester) async {
    await _open(tester, FakeAuthRepository());
    await _fill(tester, email: 'matt@school.edu');
    await _submit(tester);
    expect(find.text('That email already has an account.'), findsOneWidget);
    expect(find.byKey(_error), findsOneWidget);
  });

  testWidgets('a system failure shows a generic error', (tester) async {
    await _open(tester, FakeAuthRepository(throwOnSignUp: true));
    await _fill(tester);
    await _submit(tester);
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
  });

  testWidgets('the button is disabled while creating and only one account is requested', (tester) async {
    final repo = _SlowSignUpRepository();
    await _open(tester, repo);
    await _fill(tester);
    await tester.tap(find.byKey(_button));
    await tester.pump();
    expect(tester.widget<FilledButton>(find.byKey(_button)).onPressed, isNull);
    await tester.tap(find.byKey(_button), warnIfMissed: false);
    await tester.pump();
    expect(repo.calls, 1);

    repo.completer.complete(const AppUser(uid: 'n1', email: 'new@school.edu'));
    await tester.pumpAndSettle();
    expect(find.byKey(_button), findsNothing);
  });

  testWidgets('signing up from the sign-in screen lands signed in, not on the form', (tester) async {
    await tester.pumpWidget(_Host(FakeAuthRepository()));
    await tester.tap(find.byKey(const Key('signUpLink')));
    await tester.pumpAndSettle();
    await _fill(tester);
    await _submit(tester);
    expect(find.text('Welcome, new@school.edu'), findsOneWidget);
    expect(find.byKey(_button), findsNothing);
    expect(find.byKey(const Key('signInButton')), findsNothing);
  });
}