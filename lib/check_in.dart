import 'event.dart';
import 'geofence.dart';

enum CheckInResult {
  success,
  outsideGeofence,
  eventNotActive,
  eventNotFound,
  alreadyCheckedIn,
  rejected,
}

CheckInResult decideCheckIn({
  required Event event,
  required LatLng position,
  required DateTime now,
}) {
  if (!event.isActiveAt(now)) return CheckInResult.eventNotActive;

  final inside = isInsideGeofence(
    point: position,
    center: event.center,
    radiusMeters: event.radiusMeters,
  );
  return inside ? CheckInResult.success : CheckInResult.outsideGeofence;
}