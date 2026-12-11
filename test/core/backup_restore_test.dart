import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/core/backup_service.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/screens/backup_restore_screen.dart';
import 'package:eventpass/events/event.dart';
import '../support/fakes.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final event1 = Event(
    id: 'e1',
    name: 'Opening Assembly',
    center: const LatLng(8.15, 123.85),
    radiusMeters: 100,
    startsAt: DateTime.utc(2026, 12, 9, 8),
    endsAt: DateTime.utc(2026, 12, 9, 10),
  );

  group('BackupService', () {
    test('exportBackup includes events and attendance', () async {
      final events = FakeEventRepository({'e1': event1});
      final attendance = FakeAttendanceRepository();
      await attendance.save(
        Attendance(
          eventId: 'e1',
          studentId: 's1',
          checkedInAt: DateTime.utc(2026, 12, 9, 8, 5),
          qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
          studentEmail: 'student@school.edu',
        ),
      );
      final service = BackupService(
        events: events,
        attendance: attendance,
        now: () => DateTime.utc(2026, 12, 9, 12),
      );

      final summary = await service.exportBackup();
      expect(summary.eventCount, 1);
      expect(summary.attendanceCount, 1);

      final decoded = jsonDecode(summary.json) as Map<String, Object?>;
      expect(decoded['version'], 1);
      expect((decoded['events'] as List).length, 1);
      expect((decoded['attendance'] as List).length, 1);
    });

    test('restoreEventsFromJson creates missing events and updates existing',
        () async {
      final events = FakeEventRepository({'e1': event1});
      final service = BackupService(
        events: events,
        attendance: FakeAttendanceRepository(),
        eventCanceller: events,
      );

      final json = jsonEncode({
        'version': 1,
        'events': [
          {
            'id': 'e1',
            'name': 'Opening Assembly Updated',
            'lat': 8.15,
            'lng': 123.85,
            'radiusMeters': 150,
            'startsAt': '2026-12-09T08:00:00.000Z',
            'endsAt': '2026-12-09T10:00:00.000Z',
            'cancelled': true,
          },
          {
            'id': 'missing-id',
            'name': 'Afternoon Session',
            'lat': 8.15,
            'lng': 123.85,
            'radiusMeters': 100,
            'startsAt': '2026-12-09T13:00:00.000Z',
            'endsAt': '2026-12-09T15:00:00.000Z',
            'cancelled': false,
          },
          {'name': ''}, // invalid, should be skipped
        ],
      });

      final result = await service.restoreEventsFromJson(json);
      expect(result.restoredEvents, 2);
      expect(result.skippedEvents, 1);

      final all = await events.listEvents();
      expect(all, hasLength(2));
      expect(all.firstWhere((e) => e.id == 'e1').name,
          'Opening Assembly Updated');
      expect(all.firstWhere((e) => e.id == 'e1').cancelled, isTrue);
    });

    test('restoreEventsFromJson rejects wrong version', () async {
      final service = BackupService(
        events: FakeEventRepository({}),
        attendance: FakeAttendanceRepository(),
      );
      expect(
        () => service.restoreEventsFromJson('{"version": 99, "events": []}'),
        throwsFormatException,
      );
    });
  });

  group('BackupRestoreScreen', () {
    testWidgets('exports backup and restores events', (tester) async {
      tester.view.physicalSize = const Size(800, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      String? clipboardText;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') {
          clipboardText = (call.arguments as Map)['text'] as String?;
        }
        return null;
      });
      addTearDown(() {
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
            .setMockMethodCallHandler(SystemChannels.platform, null);
      });

      final events = FakeEventRepository({'e1': event1});
      final service = BackupService(
        events: events,
        attendance: FakeAttendanceRepository(),
      );

      await tester.pumpWidget(MaterialApp(
        home: BackupRestoreScreen(service: service),
      ));

      await tester.tap(find.byKey(const Key('createBackupButton')));
      await tester.pumpAndSettle();

      expect(clipboardText, isNotNull);
      expect(find.byKey(const Key('backupStatusMessage')), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('restoreJsonField')),
        clipboardText!,
      );
      await tester.tap(find.byKey(const Key('restoreBackupButton')));
      await tester.pumpAndSettle();

      expect(find.text('Restored 1 events (0 skipped).'), findsOneWidget);
    });
  });
}
