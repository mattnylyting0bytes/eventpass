import 'package:geolocator/geolocator.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';

class GeolocatorLocationProvider implements LocationProvider {
  const GeolocatorLocationProvider();

  @override
  Future<LocationReading> currentPosition() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return const LocationReading.failed(LocationStatus.serviceDisabled);
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return const LocationReading.failed(LocationStatus.permissionDenied);
    }

    final p = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: Duration(seconds: 15),
      ),
    );
    return LocationReading.ok(LatLng(p.latitude, p.longitude));
  }
}