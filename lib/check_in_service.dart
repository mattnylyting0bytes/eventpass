import 'attendance.dart';
import 'check_in.dart';
import 'geofence.dart';
import 'qr.dart';
import 'repositories.dart';

class CheckInService {
  const CheckInService({
    required EventRepository events,
    required AttendanceRepository attendance,
  })  : _events = events,
        _attendance = attendance;

  final EventRepository _events;
  final AttendanceRepository _attendance;

  /// [studentEmail] is saved with the record so the admin can see who checked
  /// in. A blank email counts as none.
  Future<CheckInResult> checkIn({
    required String eventId,
    required String studentId,
    required String qrToken,
    required LatLng position,
    required DateTime now,
    String? studentEmail,
  }) async {
    if (eventId.trim().isEmpty) {
      throw ArgumentError.value(eventId, 'eventId', 'Must not be blank');
    }
    if (studentId.trim().isEmpty) {
      throw ArgumentError.value(studentId, 'studentId', 'Must not be blank');
    }
    if (!isValidQrToken(qrToken)) {
      throw ArgumentError('qrToken is malformed');
    }

    final event = await _events.getEvent(eventId);
    if (event == null) return CheckInResult.eventNotFound;

    final decision = decideCheckIn(event: event, position: position, now: now);
    if (decision != CheckInResult.success) return decision;

    if (await _attendance.hasCheckedIn(eventId: eventId, studentId: studentId)) {
      return CheckInResult.alreadyCheckedIn;
    }

    final email = studentEmail?.trim();
    try {
      await _attendance.save(Attendance(
        eventId: eventId,
        studentId: studentId,
        checkedInAt: now,
        qrToken: qrToken,
        studentEmail: (email == null || email.isEmpty) ? null : email,
      ));
    } on AttendanceRejectedException {
      return CheckInResult.rejected;
    }
    return CheckInResult.success;
  }
}