import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/screens/profile_screen.dart';
import 'package:eventpass/auth/screens/sign_in_screen.dart';
import '../support/fake_auth.dart';

void main() {
  testWidgets('SignInScreen opens Terms & Conditions dialog', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: SignInScreen(
        auth: AuthService(FakeAuthRepository()),
        onSignedIn: (_) {},
      ),
    ));

    expect(find.byKey(const Key('signInTermsButton')), findsOneWidget);
    await tester.tap(find.byKey(const Key('signInTermsButton')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('termsDialog')), findsOneWidget);
    expect(find.text('1. Authorized Use'), findsOneWidget);

    await tester.tap(find.byKey(const Key('closeTermsButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('termsDialog')), findsNothing);
  });

  testWidgets('ProfileScreen opens Terms & Conditions for Student and Admin',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    for (final role in ['Student', 'Admin']) {
      await tester.pumpWidget(MaterialApp(
        home: ProfileScreen(
          user: const AppUser(uid: 'u1', email: 'user@school.edu'),
          roleLabel: role,
          onSignOut: () async {},
        ),
      ));

      await tester.tap(find.byKey(const Key('profileTermsButton')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('termsDialog')), findsOneWidget);
      await tester.tap(find.byKey(const Key('closeTermsButton')));
      await tester.pumpAndSettle();
    }
  });
}
