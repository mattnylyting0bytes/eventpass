import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/role_gate.dart';
import '../support/fake_admin_repository.dart';

Future<void> _pumpGate(WidgetTester tester, FakeAdminRepository repo) async {
  await tester.pumpWidget(MaterialApp(
    home: RoleGate(
      user: const AppUser(uid: 'u1', email: 'matt@school.edu'),
      admins: repo,
      adminBuilder: (_) => const Text('ADMIN VIEW'),
      studentBuilder: (_) => const Text('STUDENT VIEW'),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('an admin sees the admin view', (tester) async {
    await _pumpGate(tester, FakeAdminRepository(adminUids: {'u1'}));
    expect(find.text('ADMIN VIEW'), findsOneWidget);
    expect(find.text('STUDENT VIEW'), findsNothing);
  });

  testWidgets('a non-admin sees the student view', (tester) async {
    await _pumpGate(tester, FakeAdminRepository());
    expect(find.text('STUDENT VIEW'), findsOneWidget);
    expect(find.text('ADMIN VIEW'), findsNothing);
  });

  testWidgets('a failed check shows an error and neither view', (tester) async {
    await _pumpGate(tester, FakeAdminRepository(adminUids: {'u1'}, fail: true));
    expect(find.text('Could not check your account.'), findsOneWidget);
    expect(find.text('ADMIN VIEW'), findsNothing);
    expect(find.text('STUDENT VIEW'), findsNothing);
  });

  testWidgets('Try again re-checks and then shows the right view', (tester) async {
    final repo = FakeAdminRepository(adminUids: {'u1'}, fail: true);
    await _pumpGate(tester, repo);
    repo.fail = false;
    await tester.tap(find.byKey(const Key('retryButton')));
    await tester.pumpAndSettle();
    expect(find.text('ADMIN VIEW'), findsOneWidget);
  });

  testWidgets('blocks admin when allowAdmin is false and allows sign out',
      (tester) async {
    var blockedCalled = false;
    var signedOut = false;
    await tester.pumpWidget(MaterialApp(
      home: RoleGate(
        user: const AppUser(uid: 'u1', email: 'admin@school.edu'),
        admins: FakeAdminRepository(adminUids: {'u1'}),
        allowAdmin: false,
        onAdminBlocked: () => blockedCalled = true,
        onSignOut: () async => signedOut = true,
        adminBuilder: (_) => const Text('ADMIN VIEW'),
        studentBuilder: (_) => const Text('STUDENT VIEW'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Admin access restricted'), findsOneWidget);
    expect(find.text('ADMIN VIEW'), findsNothing);
    expect(find.text('STUDENT VIEW'), findsNothing);
    expect(blockedCalled, isTrue);

    await tester.tap(find.byKey(const Key('restrictedDeviceSignOutButton')));
    await tester.pumpAndSettle();
    expect(signedOut, isTrue);
  });

  testWidgets('still allows students when allowAdmin is false', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: RoleGate(
        user: const AppUser(uid: 's1', email: 'student@school.edu'),
        admins: FakeAdminRepository(adminUids: {'u1'}),
        allowAdmin: false,
        adminBuilder: (_) => const Text('ADMIN VIEW'),
        studentBuilder: (_) => const Text('STUDENT VIEW'),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('STUDENT VIEW'), findsOneWidget);
    expect(find.text('ADMIN VIEW'), findsNothing);
  });
}