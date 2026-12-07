import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/core/location.dart';

void main() {
  group('readingFromFix', () {
    test('a real fix gives an ok reading with the position', () {
      final r = readingFromFix(latitude: 8.15, longitude: 123.85, isMocked: false);
      expect(r.status, LocationStatus.ok);
      expect(r.position?.latitude, 8.15);
      expect(r.position?.longitude, 123.85);
    });

    test('a mocked fix is refused and has no position', () {
      final r = readingFromFix(latitude: 8.15, longitude: 123.85, isMocked: true);
      expect(r.status, LocationStatus.mockedLocation);
      expect(r.position, isNull);
    });

    test('a mocked fix is refused whatever the coordinates', () {
      for (final (lat, lng) in [(0.0, 0.0), (8.15, 123.85), (-89.9, 179.9)]) {
        final r = readingFromFix(latitude: lat, longitude: lng, isMocked: true);
        expect(r.status, LocationStatus.mockedLocation);
        expect(r.position, isNull);
      }
    });
  });
}