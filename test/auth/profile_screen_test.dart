import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/screens/profile_screen.dart';
import '../support/fake_auth.dart';

void main() {
  const user = AppUser(uid: 'u1', email: 'student@school.edu');

  testWidgets('shows email, role badge, reset link, and sign out', (tester) async {
    var signedOut = false;
    final authRepo = FakeAuthRepository();
    await tester.pumpWidget(MaterialApp(
      home: ProfileScreen(
        user: user,
        roleLabel: 'Student',
        auth: AuthService(authRepo),
        onSignOut: () async => signedOut = true,
      ),
    ));

    expect(find.byKey(const Key('profileEmail')), findsOneWidget);
    expect(find.text('student@school.edu'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);

    await tester.tap(find.text('Reset password'));
    await tester.pumpAndSettle();
    expect(find.text('Password reset email sent if an account exists.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('profileSignOutButton')));
    await tester.pumpAndSettle();
    expect(signedOut, isTrue);
  });
}
