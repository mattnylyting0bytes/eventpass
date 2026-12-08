import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event.dart';

final DateTime _start = DateTime.utc(2026, 12, 1, 8);
final DateTime _end = DateTime.utc(2026, 12, 1, 17);

NewEvent _parse({
  String name = 'Foundation Day',
  String latitude = '8.15',
  String longitude = '123.85',
  String radius = '100',
  DateTime? startsAt,
  DateTime? endsAt,
}) =>
    NewEvent.parse(
      name: name,
      latitude: latitude,
      longitude: longitude,
      radiusMeters: radius,
      startsAt: startsAt ?? _start,
      endsAt: endsAt ?? _end,
    );

Matcher _fails(String message) => throwsA(
      isA<FormatException>().having((e) => e.message, 'message', message),
    );

const String _latMessage = 'Latitude must be a number from -90 to 90.';
const String _lngMessage = 'Longitude must be a number from -180 to 180.';
const String _radiusMessage = 'Radius must be more than 0 and at most 5000 meters.';

void main() {
  group('NewEvent.parse', () {
    test('valid input gives a new event, with the name trimmed', () {
      final e = _parse(name: '  Foundation Day  ', latitude: ' 8.15 ', radius: '100.5');
      expect(e.name, 'Foundation Day');
      expect(e.center.latitude, 8.15);
      expect(e.center.longitude, 123.85);
      expect(e.radiusMeters, 100.5);
      expect(e.startsAt, _start);
      expect(e.endsAt, _end);
    });

    test('a blank name is rejected', () {
      expect(() => _parse(name: '   '), _fails('Enter the event name.'));
    });

    test('a name of 100 characters is accepted and 101 is rejected', () {
      expect(_parse(name: 'a' * 100).name.length, 100);
      expect(
        () => _parse(name: 'a' * 101),
        _fails('The name must be at most 100 characters.'),
      );
    });

    test('latitude must be a number from -90 to 90', () {
      for (final bad in ['', 'abc', '91', '-91', 'NaN', 'Infinity']) {
        expect(() => _parse(latitude: bad), _fails(_latMessage), reason: bad);
      }
      expect(_parse(latitude: '90').center.latitude, 90);
      expect(_parse(latitude: '-90').center.latitude, -90);
    });

    test('longitude must be a number from -180 to 180', () {
      for (final bad in ['', 'abc', '181', '-181', 'NaN', 'Infinity']) {
        expect(() => _parse(longitude: bad), _fails(_lngMessage), reason: bad);
      }
      expect(_parse(longitude: '180').center.longitude, 180);
      expect(_parse(longitude: '-180').center.longitude, -180);
    });

    test('radius must be more than 0 and at most 5000', () {
      for (final bad in ['', 'abc', '0', '-5', '5001', 'NaN', 'Infinity']) {
        expect(() => _parse(radius: bad), _fails(_radiusMessage), reason: bad);
      }
      expect(_parse(radius: '0.5').radiusMeters, 0.5);
      expect(_parse(radius: '5000').radiusMeters, 5000);
    });

    test('a missing start is rejected', () {
      expect(
        () => NewEvent.parse(
          name: 'A',
          latitude: '8.15',
          longitude: '123.85',
          radiusMeters: '100',
          startsAt: null,
          endsAt: _end,
        ),
        _fails('Choose a start date and time.'),
      );
    });

    test('a missing end is rejected', () {
      expect(
        () => NewEvent.parse(
          name: 'A',
          latitude: '8.15',
          longitude: '123.85',
          radiusMeters: '100',
          startsAt: _start,
          endsAt: null,
        ),
        _fails('Choose an end date and time.'),
      );
    });

    test('the end must be after the start', () {
      const message = 'The end must be after the start.';
      expect(() => _parse(endsAt: _start), _fails(message));
      expect(
        () => _parse(endsAt: _start.subtract(const Duration(minutes: 1))),
        _fails(message),
      );
    });
  });
}