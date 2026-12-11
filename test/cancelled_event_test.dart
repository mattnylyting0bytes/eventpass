import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/check_in.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/attendance/screens/check_in_screen.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_mapping.dart';
import 'package:eventpass/qr/qr.dart';
import 'support/fake_location.dart';
import 'support/fakes.dart';

final DateTime _now = DateTime.utc(2026, 12, 6, 9);

const LatLng _inside = LatLng(8.1505, 123.85);
const LatLng _far = LatLng(9.0, 124.0);

Map<String, Object?> _base({DateTime? startsAt, DateTime? endsAt}) => {
      'name': 'Foundation Day',
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': startsAt ?? _now.subtract(const Duration(hours: 1)),
      'endsAt': endsAt ?? _now.add(const Duration(hours: 1)),
    };

Event _event({bool? cancelled, DateTime? startsAt, DateTime? endsAt}) =>
    Event.fromMap('e1', {
      ..._base(startsAt: startsAt, endsAt: endsAt),
      'cancelled': ?cancelled,
    });

void main() {
  group('reading the cancelled field', () {
    test('an event without the field is not cancelled', () {
      expect(_event().cancelled, isFalse);
    });

    test('cancelled: true is read', () {
      expect(_event(cancelled: true).cancelled, isTrue);
    });

    test('a cancelled value that is not true or false is rejected', () {
      expect(
        () => Event.fromMap('e1', {..._base(), 'cancelled': 'yes'}),
        throwsFormatException,
      );
    });

    test('saved data with cancelled true reads back as cancelled', () {
      final event = eventFromFirestoreData('e1', {..._base(), 'cancelled': true});
      expect(event.cancelled, isTrue);
    });
  });

  group('lists', () {
    test('openEvents drops cancelled events', () {
      final open = _event();
      final cancelled = Event.fromMap('e2', {..._base(), 'cancelled': true});
      expect(openEvents([open, cancelled], _now), [open]);
    });

    test('sortedByStart keeps cancelled events, so admins still see them', () {
      final open = _event();
      final cancelled = Event.fromMap('e2', {..._base(), 'cancelled': true});
      expect(sortedByStart([open, cancelled]).length, 2);
    });
  });

  group('decideCheckIn', () {
    test('a cancelled event that is open and inside the area is refused', () {
      final result = decideCheckIn(
        event: _event(cancelled: true),
        position: _inside,
        now: _now,
      );
      expect(result, CheckInResult.eventCancelled);
    });

    test('cancelled wins even when outside the area and closed', () {
      final closed = _event(
        cancelled: true,
        startsAt: _now.subtract(const Duration(hours: 5)),
        endsAt: _now.subtract(const Duration(hours: 3)),
      );
      expect(
        decideCheckIn(event: closed, position: _far, now: _now),
        CheckInResult.eventCancelled,
      );
    });

    test('an event that is not cancelled still succeeds', () {
      expect(
        decideCheckIn(event: _event(), position: _inside, now: _now),
        CheckInResult.success,
      );
    });
  });

  testWidgets('scanning for a cancelled event says so and saves nothing', (tester) async {
    final attendance = FakeAttendanceRepository();
    await tester.pumpWidget(MaterialApp(
      home: CheckInScreen(
        eventId: 'e1',
        studentId: 's1',
        service: CheckInService(
          events: FakeEventRepository({'e1': _event(cancelled: true)}),
          attendance: attendance,
        ),
        location: FakeLocationProvider(const LocationReading.ok(_inside)),
        scannerBuilder: (onScanned) => TextButton(
          key: const Key('scan'),
          onPressed: () => onScanned(
            buildQrPayload(eventId: 'e1', token: 'AAAAAAAAAAAAAAAAAAAAAA'),
          ),
          child: const Text('scan'),
        ),
        now: () => _now,
      ),
    ));
    await tester.tap(find.byKey(const Key('scan')));
    await tester.pumpAndSettle();
    expect(find.text('This event was cancelled.'), findsOneWidget);
    expect(attendance.saved, isEmpty);
  });
}