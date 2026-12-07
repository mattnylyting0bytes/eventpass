import 'package:eventpass/events/event.dart';
import 'package:eventpass/core/geofence.dart';

enum CheckInResult {
  success,
  outsideGeofence,
  eventNotActive,
  eventCancelled,
  eventNotFound,
  alreadyCheckedIn,
  rejected,
  invalidCode,
  codeAlreadyUsed,
  invalidEmail,
}

CheckInResult decideCheckIn({
  required Event event,
  required LatLng position,
  required DateTime now,
}) {
  if (event.cancelled) return CheckInResult.eventCancelled;
  if (!event.isActiveAt(now)) return CheckInResult.eventNotActive;

  final inside = isInsideGeofence(
    point: position,
    center: event.center,
    radiusMeters: event.radiusMeters,
  );
  return inside ? CheckInResult.success : CheckInResult.outsideGeofence;
}