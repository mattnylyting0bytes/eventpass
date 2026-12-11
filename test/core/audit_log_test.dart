import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/core/audit_log.dart';
import 'package:eventpass/core/screens/audit_log_screen.dart';

class _FakeAuditLogRepository implements AuditLogRepository {
  _FakeAuditLogRepository({this.initial = const [], this.throwOnRead = false});

  final List<AuditLogEntry> initial;
  final bool throwOnRead;
  final List<AuditLogEntry> recorded = [];

  @override
  Future<void> record(AuditLogEntry entry) async {
    recorded.add(entry);
  }

  @override
  Future<List<AuditLogEntry>> listLogs({int limit = 100}) async {
    if (throwOnRead) throw StateError('boom');
    return initial;
  }
}

void main() {
  group('AuditLogEntry', () {
    test('round-trips toMap and fromMap', () {
      final now = DateTime.utc(2026, 12, 9, 10, 0);
      final entry = AuditLogEntry(
        id: 'a1',
        action: 'sign_in',
        category: AuditCategory.auth,
        actorUid: 'u1',
        actorEmail: 'matt@school.edu',
        details: 'User signed in.',
        suspicious: false,
        createdAt: now,
      );
      final parsed = AuditLogEntry.fromMap('a1', entry.toMap());
      expect(parsed.action, 'sign_in');
      expect(parsed.category, AuditCategory.auth);
      expect(parsed.actorEmail, 'matt@school.edu');
      expect(parsed.suspicious, isFalse);
      expect(parsed.createdAt, now);
    });

    test('rejects invalid category', () {
      expect(
        () => AuditLogEntry.fromMap('a1', {
          'action': 'sign_in',
          'category': 'unknown',
          'actorUid': 'u1',
          'actorEmail': 'matt@school.edu',
          'details': 'User signed in.',
          'suspicious': false,
          'createdAt': DateTime.utc(2026, 12, 9),
        }),
        throwsFormatException,
      );
    });

    test('recordAuditBestEffort swallows repository failures', () async {
      final repo = _FailingAuditLogRepository();
      await recordAuditBestEffort(
        repo,
        action: 'sign_in',
        category: AuditCategory.auth,
        actorUid: 'u1',
        actorEmail: 'matt@school.edu',
        details: 'User signed in.',
      );
    });
  });

  group('AuditLogScreen', () {
    final logs = [
      AuditLogEntry(
        id: '1',
        action: 'sign_in',
        category: AuditCategory.auth,
        actorUid: 'u1',
        actorEmail: 'student@school.edu',
        details: 'Signed in on mobile.',
        suspicious: false,
        createdAt: DateTime.utc(2026, 12, 9, 9, 0),
      ),
      AuditLogEntry(
        id: '2',
        action: 'check_in_mock_gps',
        category: AuditCategory.checkIn,
        actorUid: 'u2',
        actorEmail: 'suspect@school.edu',
        details: 'Mock GPS location detected.',
        suspicious: true,
        createdAt: DateTime.utc(2026, 12, 9, 9, 5),
      ),
    ];

    testWidgets('filters by suspicious and search query', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AuditLogScreen(repository: _FakeAuditLogRepository(initial: logs)),
      ));
      await tester.pumpAndSettle();

      expect(find.text('sign_in'), findsOneWidget);
      expect(find.text('check_in_mock_gps'), findsOneWidget);
      expect(find.text('Suspicious'), findsNWidgets(2)); // chip + badge

      await tester.tap(find.byKey(const Key('auditFilterSuspicious')));
      await tester.pumpAndSettle();

      expect(find.text('sign_in'), findsNothing);
      expect(find.text('check_in_mock_gps'), findsOneWidget);

      await tester.tap(find.byKey(const Key('auditFilterAll')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('auditSearch')), 'student@');
      await tester.pumpAndSettle();

      expect(find.text('sign_in'), findsOneWidget);
      expect(find.text('check_in_mock_gps'), findsNothing);
    });

    testWidgets('shows error view on failure', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AuditLogScreen(
          repository: _FakeAuditLogRepository(throwOnRead: true),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Could not load audit logs.'), findsOneWidget);
    });
  });
}

class _FailingAuditLogRepository implements AuditLogRepository {
  @override
  Future<void> record(AuditLogEntry entry) async {
    throw StateError('offline');
  }

  @override
  Future<List<AuditLogEntry>> listLogs({int limit = 100}) async => const [];
}
