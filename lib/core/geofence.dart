import 'dart:math' as math;

class LatLng {
  const LatLng(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
}

const double _earthRadiusMeters = 6371000;

void validateLatLng(LatLng p, String name) {
  final okLat = p.latitude.isFinite && p.latitude >= -90 && p.latitude <= 90;
  final okLng = p.longitude.isFinite && p.longitude >= -180 && p.longitude <= 180;
  if (!okLat || !okLng) {
    throw ArgumentError.value('${p.latitude}, ${p.longitude}', name, 'Invalid coordinates');
  }
}

double _rad(double deg) => deg * math.pi / 180;

/// Haversine distance in meters.
double distanceMeters(LatLng a, LatLng b) {
  validateLatLng(a, 'a');
  validateLatLng(b, 'b');
  final dLat = _rad(b.latitude - a.latitude);
  final dLng = _rad(b.longitude - a.longitude);
  final h = math.pow(math.sin(dLat / 2), 2) +
      math.cos(_rad(a.latitude)) * math.cos(_rad(b.latitude)) * math.pow(math.sin(dLng / 2), 2);
  return 2 * _earthRadiusMeters * math.asin(math.min(1.0, math.sqrt(h)));
}

bool isInsideGeofence({
  required LatLng point,
  required LatLng center,
  required double radiusMeters,
}) {
  if (!radiusMeters.isFinite || radiusMeters < 0) {
    throw ArgumentError.value(radiusMeters, 'radiusMeters', 'Must be a finite number >= 0');
  }
  return distanceMeters(point, center) <= radiusMeters;
}