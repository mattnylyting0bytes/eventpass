import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event.dart';

Event _event(String id, DateTime start, DateTime end) => Event.fromMap(id, {
      'name': 'Event $id',
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': start,
      'endsAt': end,
    });

final DateTime _now = DateTime.utc(2026, 11, 20, 10);

void main() {
  group('openEvents', () {
    test('empty list gives an empty list', () {
      expect(openEvents(const [], _now), isEmpty);
    });

    test('keeps an event that is open now', () {
      final e = _event('a', _now.subtract(const Duration(hours: 1)),
          _now.add(const Duration(hours: 1)));
      expect(openEvents([e], _now), [e]);
    });

    test('drops an event that has not started', () {
      final e = _event('a', _now.add(const Duration(minutes: 1)),
          _now.add(const Duration(hours: 2)));
      expect(openEvents([e], _now), isEmpty);
    });

    test('drops an event that already ended', () {
      final e = _event('a', _now.subtract(const Duration(hours: 2)),
          _now.subtract(const Duration(minutes: 1)));
      expect(openEvents([e], _now), isEmpty);
    });

    test('start and end moments count as open', () {
      final atStart = _event('a', _now, _now.add(const Duration(hours: 1)));
      final atEnd = _event('b', _now.subtract(const Duration(hours: 1)), _now);
      expect(openEvents([atStart, atEnd], _now).length, 2);
    });

    test('sorts by start time, then by id', () {
      final late = _event('c', _now.subtract(const Duration(hours: 1)),
          _now.add(const Duration(hours: 5)));
      final earlyB = _event('b', _now.subtract(const Duration(hours: 3)),
          _now.add(const Duration(hours: 5)));
      final earlyA = _event('a', _now.subtract(const Duration(hours: 3)),
          _now.add(const Duration(hours: 5)));
      expect(openEvents([late, earlyB, earlyA], _now), [earlyA, earlyB, late]);
    });

    test('does not change the list it was given', () {
      final x = _event('x', _now.subtract(const Duration(hours: 1)),
          _now.add(const Duration(hours: 1)));
      final y = _event('y', _now.subtract(const Duration(hours: 2)),
          _now.add(const Duration(hours: 1)));
      final input = [x, y];
      openEvents(input, _now);
      expect(input, [x, y]);
    });
  });
}