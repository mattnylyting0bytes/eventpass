import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/access_management.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/role_gate.dart';
import 'package:eventpass/auth/screens/access_management_screen.dart';
import '../support/fake_admin_repository.dart';

class _FakeAccessManagementRepository implements AccessManagementRepository {
  _FakeAccessManagementRepository(this.users);

  final List<UserAccessRecord> users;

  @override
  Future<void> syncOwnProfile({
    required String uid,
    required String email,
  }) async {}

  @override
  Future<bool> isDisabled(String uid) async {
    final idx = users.indexWhere((u) => u.uid == uid);
    return idx >= 0 && users[idx].disabled;
  }

  @override
  Future<List<UserAccessRecord>> listUsers() async => List.of(users);

  @override
  Future<void> setRole({required String uid, required String role}) async {
    final idx = users.indexWhere((u) => u.uid == uid);
    if (idx < 0) return;
    final old = users[idx];
    users[idx] = UserAccessRecord(
      uid: old.uid,
      email: old.email,
      role: role,
      disabled: old.disabled,
      updatedAt: old.updatedAt,
    );
  }

  @override
  Future<void> setDisabled({
    required String uid,
    required bool disabled,
  }) async {
    final idx = users.indexWhere((u) => u.uid == uid);
    if (idx < 0) return;
    final old = users[idx];
    users[idx] = UserAccessRecord(
      uid: old.uid,
      email: old.email,
      role: old.role,
      disabled: disabled,
      updatedAt: old.updatedAt,
    );
  }
}

void main() {
  group('RoleGate access suspension', () {
    testWidgets('blocks disabled user and offers sign out', (tester) async {
      var signedOut = false;
      final access = _FakeAccessManagementRepository([
        UserAccessRecord(
          uid: 'u1',
          email: 'suspended@school.edu',
          role: 'student',
          disabled: true,
          updatedAt: DateTime.utc(2026, 12, 9),
        ),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: RoleGate(
          user: const AppUser(uid: 'u1', email: 'suspended@school.edu'),
          admins: FakeAdminRepository(),
          accessManager: access,
          onSignOut: () async => signedOut = true,
          adminBuilder: (_) => const Text('Admin'),
          studentBuilder: (_) => const Text('Student'),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Access suspended'), findsOneWidget);
      expect(find.text('Student'), findsNothing);

      await tester.tap(find.byKey(const Key('suspendedSignOutButton')));
      await tester.pumpAndSettle();
      expect(signedOut, isTrue);
    });
  });

  group('AccessManagementScreen', () {
    testWidgets('updates user role and suspends access', (tester) async {
      final repo = _FakeAccessManagementRepository([
        UserAccessRecord(
          uid: 'admin1',
          email: 'admin@school.edu',
          role: 'admin',
          disabled: false,
          updatedAt: DateTime.utc(2026, 12, 9),
        ),
        UserAccessRecord(
          uid: 'u2',
          email: 'student@school.edu',
          role: 'student',
          disabled: false,
          updatedAt: DateTime.utc(2026, 12, 9),
        ),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: AccessManagementScreen(
          repository: repo,
          currentUid: 'admin1',
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('toggleRole_u2')));
      await tester.pumpAndSettle();
      expect(repo.users[1].role, 'admin');

      await tester.tap(find.byKey(const Key('toggleDisable_u2')));
      await tester.pumpAndSettle();
      expect(repo.users[1].disabled, isTrue);
    });
  });
}
