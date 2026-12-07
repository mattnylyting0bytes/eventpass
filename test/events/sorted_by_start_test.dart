import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event.dart';

Event _event(String id, DateTime start) => Event.fromMap(id, {
      'name': 'Event $id',
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': start,
      'endsAt': start.add(const Duration(hours: 2)),
    });

final DateTime _base = DateTime.utc(2026, 11, 20, 10);

void main() {
  group('sortedByStart', () {
    test('sorts by start time, then by id, whatever the event state', () {
      final late = _event('c', _base.add(const Duration(days: 3)));
      final past = _event('z', _base.subtract(const Duration(days: 3)));
      final tieB = _event('b', _base);
      final tieA = _event('a', _base);
      expect(sortedByStart([late, tieB, past, tieA]), [past, tieA, tieB, late]);
    });

    test('does not change the list it was given', () {
      final x = _event('x', _base);
      final y = _event('y', _base.subtract(const Duration(hours: 1)));
      final input = [x, y];
      sortedByStart(input);
      expect(input, [x, y]);
    });
  });
}