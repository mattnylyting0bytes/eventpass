import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'attendance.dart';
import 'event.dart';
import 'qr.dart';

Object? _convert(Object? value) =>
    value is Timestamp ? value.toDate().toUtc() : value;

Event eventFromFirestoreData(String id, Map<String, Object?> data) {
  return Event.fromMap(id, {
    for (final entry in data.entries) entry.key: _convert(entry.value),
  });
}

/// The fields saved for a new event. Same shape that [eventFromFirestoreData] reads.
Map<String, Object?> newEventToData(NewEvent event) => {
      'name': event.name,
      'lat': event.center.latitude,
      'lng': event.center.longitude,
      'radiusMeters': event.radiusMeters,
      'startsAt': Timestamp.fromDate(event.startsAt),
      'endsAt': Timestamp.fromDate(event.endsAt),
    };

/// Builds events from raw documents (id -> data). A broken document is
/// skipped and logged, so one bad event cannot hide the others.
List<Event> eventsFromFirestoreDocs(Map<String, Map<String, Object?>> docs) {
  final events = <Event>[];
  for (final entry in docs.entries) {
    try {
      events.add(eventFromFirestoreData(entry.key, entry.value));
    } on FormatException catch (e) {
      debugPrint('Skipped event "${entry.key}": ${e.message}');
    } on ArgumentError catch (e) {
      debugPrint('Skipped event "${entry.key}": ${e.message}');
    }
  }
  return events;
}

/// The fields saved for an attendance record. The email is only included
/// when there is one.
Map<String, Object?> attendanceToData(Attendance attendance) => {
      'eventId': attendance.eventId,
      'studentId': attendance.studentId,
      'checkedInAt': Timestamp.fromDate(attendance.checkedInAt),
      'qrToken': attendance.qrToken,
      if (attendance.studentEmail != null)
        'studentEmail': attendance.studentEmail,
    };

/// Builds attendance records from raw documents (id -> data). A broken
/// document is skipped and logged, so one bad record cannot hide the others.
List<Attendance> attendanceFromFirestoreDocs(
  Map<String, Map<String, Object?>> docs,
) {
  final records = <Attendance>[];
  for (final entry in docs.entries) {
    try {
      records.add(Attendance.fromMap({
        for (final field in entry.value.entries)
          field.key: _convert(field.value),
      }));
    } on FormatException catch (e) {
      debugPrint('Skipped attendance "${entry.key}": ${e.message}');
    }
  }
  return records;
}

/// Rejects blank IDs and IDs with '/', which would change the Firestore path.
void validateDocId(String value, String name) {
  if (value.trim().isEmpty || value.contains('/')) {
    throw ArgumentError.value(value, name, 'Must be non-blank and not contain "/"');
  }
}

String attendanceDocId({required String eventId, required String studentId}) {
  validateDocId(eventId, 'eventId');
  validateDocId(studentId, 'studentId');
  return '${eventId}_$studentId';
}

/// Token fields only. The repository adds the server-set `rotatedAt`.
Map<String, Object?> qrWindowToData(QrWindow window) => {
      'current': window.current.value,
      if (window.previous != null) 'previous': window.previous!.value,
    };