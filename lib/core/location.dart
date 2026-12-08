import 'package:eventpass/core/geofence.dart';

enum LocationStatus { ok, permissionDenied, serviceDisabled, mockedLocation }

class LocationReading {
  const LocationReading.ok(LatLng this.position) : status = LocationStatus.ok;
  const LocationReading.failed(this.status) : position = null;

  final LocationStatus status;
  final LatLng? position;
}

/// Turns a raw GPS fix into a reading. A fix from a mock-location app is refused.
LocationReading readingFromFix({
  required double latitude,
  required double longitude,
  required bool isMocked,
}) {
  if (isMocked) {
    return const LocationReading.failed(LocationStatus.mockedLocation);
  }
  return LocationReading.ok(LatLng(latitude, longitude));
}

abstract interface class LocationProvider {
  Future<LocationReading> currentPosition();
}