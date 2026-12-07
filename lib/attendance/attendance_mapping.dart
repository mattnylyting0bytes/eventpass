import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:eventpass/attendance/attendance.dart';

Object? _convert(Object? value) =>
    value is Timestamp ? value.toDate().toUtc() : value;

/// The fields saved for an attendance record. The email is only included
/// when there is one.
Map<String, Object?> attendanceToData(Attendance attendance) => {
      'eventId': attendance.eventId,
      'studentId': attendance.studentId,
      'checkedInAt': Timestamp.fromDate(attendance.checkedInAt),
      'qrToken': attendance.qrToken,
      if (attendance.studentEmail != null)
        'studentEmail': attendance.studentEmail,
      if (attendance.recordedByUid != null)
        'recordedByUid': attendance.recordedByUid,
      if (attendance.checkInMethod != null)
        'checkInMethod': attendance.checkInMethod,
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
