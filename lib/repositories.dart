import 'attendance.dart';
import 'event.dart';

/// Thrown when the database refuses to save an attendance record (for example an expired QR code).
class AttendanceRejectedException implements Exception {
  const AttendanceRejectedException();
}

/// Thrown when an event that should be changed no longer exists.
class EventNotFoundException implements Exception {
  const EventNotFoundException();
}

abstract interface class EventRepository {
  Future<Event?> getEvent(String id);

  /// All events. The caller decides which ones to show.
  Future<List<Event>> listEvents();

  /// Saves a new event and returns it with its new id.
  Future<Event> createEvent(NewEvent event);

  /// Replaces the details of an existing event and returns it.
  /// Throws [EventNotFoundException] when there is no such event.
  Future<Event> updateEvent(String id, NewEvent event);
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