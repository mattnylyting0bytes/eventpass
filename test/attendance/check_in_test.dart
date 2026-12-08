import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/check_in.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/core/geofence.dart';

void main() {
  final start = DateTime.utc(2026, 11, 20, 8);
  final end = DateTime.utc(2026, 11, 20, 17);
  final during = start.add(const Duration(hours: 2));
  final before = start.subtract(const Duration(minutes: 1));

  final event = Event.fromMap('e1', {
    'name': 'Foundation Day',
    'lat': 8.15,
    'lng': 123.85,
    'radiusMeters': 100,
    'startsAt': start,
    'endsAt': end,
  });

  const inside = LatLng(8.1505, 123.85); // ~55 m away
  const outside = LatLng(8.1550, 123.85); // ~556 m away

  group('decideCheckIn', () {
    test('active and inside returns success', () {
      expect(decideCheckIn(event: event, position: inside, now: during),
          CheckInResult.success);
    });
    test('active and outside returns outsideGeofence', () {
      expect(decideCheckIn(event: event, position: outside, now: during),
          CheckInResult.outsideGeofence);
    });
    test('not active and inside returns eventNotActive', () {
      expect(decideCheckIn(event: event, position: inside, now: before),
          CheckInResult.eventNotActive);
    });
    test('not active and outside returns eventNotActive', () {
      expect(decideCheckIn(event: event, position: outside, now: before),
          CheckInResult.eventNotActive);
    });
    test('exactly at start time and inside returns success', () {
      expect(decideCheckIn(event: event, position: inside, now: start),
          CheckInResult.success);
    });
    test('invalid position throws ArgumentError', () {
      expect(
        () => decideCheckIn(event: event, position: const LatLng(91, 0), now: during),
        throwsArgumentError,
      );
    });
  });
}