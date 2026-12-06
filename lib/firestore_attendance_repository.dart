import 'package:cloud_firestore/cloud_firestore.dart';
import 'attendance.dart';
import 'firestore_mapping.dart';
import 'repositories.dart';

class FirestoreAttendanceRepository implements AttendanceRepository {
  const FirestoreAttendanceRepository(this._db);
  final FirebaseFirestore _db;

  DocumentReference<Map<String, dynamic>> _doc(String eventId, String studentId) =>
      _db
          .collection('attendance')
          .doc(attendanceDocId(eventId: eventId, studentId: studentId));

  @override
  Future<bool> hasCheckedIn({
    required String eventId,
    required String studentId,
  }) async {
    final snap = await _doc(eventId, studentId).get();
    return snap.exists;
  }

  @override
  Future<void> save(Attendance attendance) async {
    try {
      await _doc(attendance.eventId, attendance.studentId)
          .set(attendanceToData(attendance));
    } on FirebaseException catch (e) {
      if (e.code == 'permission-denied') throw const AttendanceRejectedException();
      rethrow;
    }
  }

  @override
  Future<List<Attendance>> listForEvent(String eventId) async {
    validateDocId(eventId, 'eventId');
    final snap = await _db
        .collection('attendance')
        .where('eventId', isEqualTo: eventId)
        .get();
    return attendanceFromFirestoreDocs({
      for (final doc in snap.docs) doc.id: doc.data(),
    });
  }

  @override
  Future<List<Attendance>> listForStudent(String studentId) async {
    validateDocId(studentId, 'studentId');
    final snap = await _db
        .collection('attendance')
        .where('studentId', isEqualTo: studentId)
        .get();
    return attendanceFromFirestoreDocs({
      for (final doc in snap.docs) doc.id: doc.data(),
    });
  }
}