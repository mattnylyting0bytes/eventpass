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
