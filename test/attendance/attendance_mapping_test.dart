import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/attendance_mapping.dart';

final DateTime _time = DateTime.utc(2026, 12, 1, 9);

Attendance _record({String? email}) => Attendance(
      eventId: 'e1',
      studentId: 's1',
      checkedInAt: _time,
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
      studentEmail: email,
    );

Map<String, Object?> _doc({bool withEmail = false}) => {
      'eventId': 'e1',
      'studentId': 's1',
      'checkedInAt': Timestamp.fromDate(_time),
      'qrToken': 'AAAAAAAAAAAAAAAAAAAAAA',
      if (withEmail) 'studentEmail': 'a@school.edu',
    };

void main() {
  group('attendanceToData', () {
    test('without an email it has exactly the four original fields', () {
      final data = attendanceToData(_record());
      expect(data.keys.toSet(), {'eventId', 'studentId', 'checkedInAt', 'qrToken'});
      expect(data['checkedInAt'], Timestamp.fromDate(_time));
    });

    test('with an email it also has studentEmail', () {
      final data = attendanceToData(_record(email: 'a@school.edu'));
      expect(data['studentEmail'], 'a@school.edu');
      expect(data.keys.length, 5);
    });
  });

  group('attendanceFromFirestoreDocs', () {
    test('no documents gives an empty list', () {
      expect(attendanceFromFirestoreDocs({}), isEmpty);
    });

    test('saved data reads back as the same record', () {
      final read = attendanceFromFirestoreDocs({
        'e1_s1': attendanceToData(_record(email: 'a@school.edu')),
      }).single;
      expect(read.eventId, 'e1');
      expect(read.studentId, 's1');
      expect(read.checkedInAt, _time);
      expect(read.studentEmail, 'a@school.edu');
    });

    test('a broken document is skipped and the rest are kept', () {
      final broken = _doc()..remove('qrToken');
      final read = attendanceFromFirestoreDocs({
        'x': broken,
        'e1_s1': _doc(withEmail: true),
      });
      expect(read.length, 1);
      expect(read.single.studentEmail, 'a@school.edu');
    });
  });
}