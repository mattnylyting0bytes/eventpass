import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/screens/profile_screen.dart';
import 'package:eventpass/core/screens/incident_list_screen.dart';
import 'package:eventpass/core/security_incident.dart';

class _FakeIncidentRepository implements IncidentRepository {
  _FakeIncidentRepository({List<SecurityIncident>? initial})
      : items = List.of(initial ?? const []);

  final List<SecurityIncident> items;

  @override
  Future<void> submit(SecurityIncident incident) async {
    items.add(incident);
  }

  @override
  Future<List<SecurityIncident>> listAll() async => List.of(items);

  @override
  Future<void> updateStatus(String id, IncidentStatus status) async {
    final idx = items.indexWhere((e) => e.id == id);
    if (idx < 0) return;
    final old = items[idx];
    items[idx] = SecurityIncident(
      id: old.id,
      reporterUid: old.reporterUid,
      reporterEmail: old.reporterEmail,
      category: old.category,
      description: old.description,
      status: status,
      createdAt: old.createdAt,
    );
  }
}

void main() {
  group('SecurityIncident validation', () {
    test('rejects blank description', () {
      expect(
        () => SecurityIncident.validateDescription('   '),
        throwsFormatException,
      );
    });

    test('rejects description over 500 chars', () {
      expect(
        () => SecurityIncident.validateDescription('a' * 501),
        throwsFormatException,
      );
    });
  });

  group('ProfileScreen incident reporting', () {
    testWidgets('submits a security incident report', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      final repo = _FakeIncidentRepository();
      await tester.pumpWidget(MaterialApp(
        home: ProfileScreen(
          user: const AppUser(uid: 'u1', email: 'student@school.edu'),
          roleLabel: 'Student',
          onSignOut: () async {},
          incidents: repo,
        ),
      ));

      await tester.tap(find.byKey(const Key('reportIncidentButton')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('incidentDescriptionField')),
        'Unknown login attempt on my account.',
      );
      await tester.tap(find.byKey(const Key('submitIncidentButton')));
      await tester.pumpAndSettle();

      expect(repo.items, hasLength(1));
      expect(repo.items.first.description,
          'Unknown login attempt on my account.');
      expect(repo.items.first.status, IncidentStatus.open);
    });
  });

  group('IncidentListScreen', () {
    testWidgets('lists open incidents and resolves one', (tester) async {
      final repo = _FakeIncidentRepository(initial: [
        SecurityIncident(
          id: 'i1',
          reporterUid: 'u1',
          reporterEmail: 'student@school.edu',
          category: IncidentCategory.unauthorizedAccess,
          description: 'Suspicious login',
          status: IncidentStatus.open,
          createdAt: DateTime.utc(2026, 12, 9, 10, 0),
        ),
      ]);

      await tester.pumpWidget(MaterialApp(
        home: IncidentListScreen(repository: repo),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Suspicious login'), findsOneWidget);

      await tester.tap(find.byKey(const Key('resolveIncident_i1')));
      await tester.pumpAndSettle();

      expect(repo.items.first.status, IncidentStatus.resolved);
      expect(find.text('No security incidents to review.'), findsOneWidget);
    });
  });
}
