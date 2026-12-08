import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/check_in.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event_repository.dart';

import '../support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);
final DateTime _during = _start.add(const Duration(hours: 2));
const LatLng _venue = LatLng(8.15, 123.85);
const LatLng _farAway = LatLng(9.0, 124.0);

Event _makeEvent({bool cancelled = false}) => Event(
      id: 'e1',
      name: 'Foundation Day',
      center: _venue,
      radiusMeters: 100,
      startsAt: _start,
      endsAt: _end,
      cancelled: cancelled,
    );

void main() {
  test('Event.fromMap defaults cancelled to false when omitted', () {
    final event = Event.fromMap('e1', {
      'name': 'Day',
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': _start,
      'endsAt': _end,
    });
    expect(event.cancelled, isFalse);
  });

  test('Event.fromMap reads cancelled when true', () {
    final event = Event.fromMap('e1', {
      'name': 'Day',
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': _start,
      'endsAt': _end,
      'cancelled': true,
    });
    expect(event.cancelled, isTrue);
  });

  test('Event.fromMap rejects non-bool cancelled', () {
    expect(
      () => Event.fromMap('e1', {
        'name': 'Day',
        'lat': 8.15,
        'lng': 123.85,
        'radiusMeters': 100,
        'startsAt': _start,
        'endsAt': _end,
        'cancelled': 'yes',
      }),
      throwsFormatException,
    );
  });

  test('openEvents excludes cancelled events', () {
    final active = _makeEvent(cancelled: false);
    final cancelled = Event(
      id: 'e2',
      name: 'Cancelled Day',
      center: _venue,
      radiusMeters: 100,
      startsAt: _start,
      endsAt: _end,
      cancelled: true,
    );
    expect(openEvents([active, cancelled], _during), [active]);
  });

  test('decideCheckIn returns eventCancelled even when inside geofence and active', () {
    final result = decideCheckIn(
      event: _makeEvent(cancelled: true),
      position: _venue,
      now: _during,
    );
    expect(result, CheckInResult.eventCancelled);
  });

  test('decideCheckIn prioritizes eventCancelled over outsideGeofence and eventNotActive', () {
    final result = decideCheckIn(
      event: _makeEvent(cancelled: true),
      position: _farAway,
      now: _start.subtract(const Duration(hours: 2)),
    );
    expect(result, CheckInResult.eventCancelled);
  });

  test('FakeEventRepository.setCancelled toggles cancelled and preserves fields', () async {
    final repo = FakeEventRepository({'e1': _makeEvent()});
    final cancelled = await repo.setCancelled('e1', cancelled: true);
    expect(cancelled.cancelled, isTrue);
    expect(cancelled.name, 'Foundation Day');

    final restored = await repo.setCancelled('e1', cancelled: false);
    expect(restored.cancelled, isFalse);
  });

  test('FakeEventRepository.setCancelled throws EventNotFoundException for unknown id', () async {
    final repo = FakeEventRepository({});
    expect(
      () => repo.setCancelled('missing', cancelled: true),
      throwsA(isA<EventNotFoundException>()),
    );
  });
}
