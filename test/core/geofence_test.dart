import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/core/geofence.dart';

void main() {
  const center = LatLng(8.1500, 123.8500);
  const near = LatLng(8.1505, 123.8500); // ~55 m north
  const far = LatLng(8.1550, 123.8500); // ~556 m north

  group('isInsideGeofence', () {
    test('same point is inside', () {
      expect(isInsideGeofence(point: center, center: center, radiusMeters: 100), isTrue);
    });
    test('near point is inside a 100 m radius', () {
      expect(isInsideGeofence(point: near, center: center, radiusMeters: 100), isTrue);
    });
    test('far point is outside a 100 m radius', () {
      expect(isInsideGeofence(point: far, center: center, radiusMeters: 100), isFalse);
    });
    test('point exactly on the boundary is inside', () {
      final d = distanceMeters(near, center);
      expect(isInsideGeofence(point: near, center: center, radiusMeters: d), isTrue);
    });
    test('radius 0 only accepts the exact center', () {
      expect(isInsideGeofence(point: near, center: center, radiusMeters: 0), isFalse);
    });
  });

  group('invalid input', () {
    test('negative radius throws', () {
      expect(() => isInsideGeofence(point: near, center: center, radiusMeters: -1), throwsArgumentError);
    });
    test('NaN radius throws', () {
      expect(() => isInsideGeofence(point: near, center: center, radiusMeters: double.nan), throwsArgumentError);
    });
    test('latitude out of range throws', () {
      expect(() => isInsideGeofence(point: const LatLng(91, 0), center: center, radiusMeters: 100), throwsArgumentError);
    });
    test('NaN longitude throws', () {
      expect(() => isInsideGeofence(point: LatLng(0, double.nan), center: center, radiusMeters: 100), throwsArgumentError);
    });
  });
}