class Attendance {
  const Attendance({
    required this.eventId,
    required this.studentId,
    required this.checkedInAt,
    required this.qrToken,
    this.studentEmail,
  });

  final String eventId;
  final String studentId;
  final DateTime checkedInAt;
  final String qrToken;

  /// Older records have no email.
  final String? studentEmail;

  factory Attendance.fromMap(Map<String, Object?> map) {
    final eventId = _text(map, 'eventId');
    final studentId = _text(map, 'studentId');
    final checkedInAt = _field<DateTime>(map, 'checkedInAt');
    final qrToken = _field<String>(map, 'qrToken');
    final rawEmail = map['studentEmail'];
    final String? studentEmail = switch (rawEmail) {
      null => null,
      String s => s,
      _ => throw FormatException(
          'Field "studentEmail" must be String, got ${rawEmail.runtimeType}',
        ),
    };
    return Attendance(
      eventId: eventId,
      studentId: studentId,
      checkedInAt: checkedInAt,
      qrToken: qrToken,
      studentEmail: studentEmail,
    );
  }
}

/// Newest check-in first (ties broken by student id).
/// Returns a new list and does not change [records].
List<Attendance> sortedByNewest(Iterable<Attendance> records) {
  final sorted = records.toList();
  sorted.sort((a, b) {
    final byTime = b.checkedInAt.compareTo(a.checkedInAt);
    return byTime != 0 ? byTime : a.studentId.compareTo(b.studentId);
  });
  return sorted;
}

String _text(Map<String, Object?> map, String key) {
  final value = _field<String>(map, key);
  if (value.trim().isEmpty) {
    throw FormatException('Field "$key" must not be blank');
  }
  return value;
}

T _field<T>(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! T) {
    throw FormatException('Field "$key" must be $T, got ${value.runtimeType}');
  }
  return value;
}