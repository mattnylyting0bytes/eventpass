import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event.dart';

void main() {
  final start = DateTime.utc(2026, 11, 20, 8);
  final end = DateTime.utc(2026, 11, 20, 17);

  Map<String, Object?> valid() => {
        'name': 'Foundation Day',
        'lat': 8.15,
        'lng': 123.85,
        'radiusMeters': 100,
        'startsAt': start,
        'endsAt': end,
      };

  group('Event.fromMap', () {
    test('parses a valid map', () {
      final e = Event.fromMap('e1', valid());
      expect(e.id, 'e1');
      expect(e.name, 'Foundation Day');
      expect(e.radiusMeters, 100.0);
    });
    test('missing name throws FormatException', () {
      final m = valid()..remove('name');
      expect(() => Event.fromMap('e1', m), throwsFormatException);
    });
    test('blank name throws FormatException', () {
      final m = valid()..['name'] = '   ';
      expect(() => Event.fromMap('e1', m), throwsFormatException);
    });
    test('wrong type for lat throws FormatException', () {
      final m = valid()..['lat'] = 'abc';
      expect(() => Event.fromMap('e1', m), throwsFormatException);
    });
    test('latitude out of range throws ArgumentError', () {
      final m = valid()..['lat'] = 91.0;
      expect(() => Event.fromMap('e1', m), throwsArgumentError);
    });
    test('zero radius throws FormatException', () {
      final m = valid()..['radiusMeters'] = 0;
      expect(() => Event.fromMap('e1', m), throwsFormatException);
    });
    test('negative radius throws FormatException', () {
      final m = valid()..['radiusMeters'] = -5;
      expect(() => Event.fromMap('e1', m), throwsFormatException);
    });
    test('endsAt before startsAt throws FormatException', () {
      final m = valid()..['endsAt'] = start.subtract(const Duration(hours: 1));
      expect(() => Event.fromMap('e1', m), throwsFormatException);
    });
  });

  group('Event.isActiveAt', () {
    final e = Event.fromMap('e1', valid());
    test('before start is not active', () {
      expect(e.isActiveAt(start.subtract(const Duration(seconds: 1))), isFalse);
    });
    test('at start is active', () => expect(e.isActiveAt(start), isTrue));
    test('in the middle is active', () {
      expect(e.isActiveAt(start.add(const Duration(hours: 2))), isTrue);
    });
    test('at end is active', () => expect(e.isActiveAt(end), isTrue));
    test('after end is not active', () {
      expect(e.isActiveAt(end.add(const Duration(seconds: 1))), isFalse);
    });
  });
}