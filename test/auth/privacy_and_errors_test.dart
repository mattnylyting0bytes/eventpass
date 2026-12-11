import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/screens/profile_screen.dart';
import 'package:eventpass/auth/screens/sign_up_screen.dart';
import '../support/fake_auth.dart';

void main() {
  testWidgets('SignUpScreen shows security and privacy notice', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: SignUpScreen(
        auth: AuthService(FakeAuthRepository()),
        onSignedIn: (_) {},
      ),
    ));

    expect(find.byKey(const Key('privacyNotice')), findsOneWidget);
    expect(find.textContaining('Keep your password private'), findsOneWidget);
  });

  testWidgets('ProfileScreen shows security and privacy responsibilities',
      (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: ProfileScreen(
        user: const AppUser(uid: 'u1', email: 'student@school.edu'),
        roleLabel: 'Student',
        onSignOut: () async {},
      ),
    ));

    expect(find.byKey(const Key('profilePrivacyNotice')), findsOneWidget);
    expect(
      find.textContaining('Security & privacy'),
      findsOneWidget,
    );
  });
}
