import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/attendance/history.dart';

Attendance _record(String eventId, DateTime at) => Attendance(
      eventId: eventId,
      studentId: 's1',
      checkedInAt: at,
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
    );

Event _event(String id, String name) => Event.fromMap(id, {
      'name': name,
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': DateTime.utc(2026, 12, 1, 8),
      'endsAt': DateTime.utc(2026, 12, 1, 17),
    });

final DateTime _base = DateTime.utc(2026, 12, 1, 9);

void main() {
  group('buildHistory', () {
    test('joins each check-in with its event name and time', () {
      final history = buildHistory(
        attendance: [_record('e1', _base)],
        events: [_event('e1', 'Foundation Day'), _event('e2', 'Science Fair')],
      );
      expect(history.length, 1);
      expect(history.single.eventId, 'e1');
      expect(history.single.eventName, 'Foundation Day');
      expect(history.single.checkedInAt, _base);
    });

    test('lists the newest first and breaks ties by event id', () {
      final history = buildHistory(
        attendance: [
          _record('e2', _base),
          _record('e3', _base.add(const Duration(hours: 1))),
          _record('e1', _base),
        ],
        events: [_event('e1', 'A'), _event('e2', 'B'), _event('e3', 'C')],
      );
      expect(history.map((h) => h.eventId), ['e3', 'e1', 'e2']);
    });

    test('a check-in whose event is missing is labelled unknown', () {
      final history = buildHistory(
        attendance: [_record('gone', _base)],
        events: [_event('e1', 'Foundation Day')],
      );
      expect(history.single.eventName, unknownEventName);
      expect(history.single.eventName, 'Unknown event');
    });

    test('no check-ins gives an empty list', () {
      final history = buildHistory(
        attendance: const [],
        events: [_event('e1', 'Foundation Day')],
      );
      expect(history, isEmpty);
    });
  });
}