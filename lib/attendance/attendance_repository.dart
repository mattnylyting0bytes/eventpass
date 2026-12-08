import 'package:eventpass/attendance/attendance.dart';

/// Thrown when the database refuses to save an attendance record (for example an expired QR code).
class AttendanceRejectedException implements Exception {
  const AttendanceRejectedException();
}

abstract interface class AttendanceRepository {
  Future<bool> hasCheckedIn({
    required String eventId,
    required String studentId,
  });

  Future<void> save(Attendance attendance);

  /// Everyone who checked in to one event, in no particular order.
  Future<List<Attendance>> listForEvent(String eventId);

  /// Everything one student checked in to, in no particular order.
  Future<List<Attendance>> listForStudent(String studentId);
}

/// Optional real-time stream of attendance records for an event.
abstract interface class AttendanceStreamRepository {
  Stream<List<Attendance>> watchForEvent(String eventId);
}
