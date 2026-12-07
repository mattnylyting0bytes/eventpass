import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';

final DateTime _time = DateTime.utc(2026, 12, 1, 9);

Map<String, Object?> _valid() => {
      'eventId': 'e1',
      'studentId': 's1',
      'checkedInAt': _time,
      'qrToken': 'AAAAAAAAAAAAAAAAAAAAAA',
    };

void main() {
  group('Attendance.fromMap', () {
    test('a record with an email is read in full', () {
      final a = Attendance.fromMap({..._valid(), 'studentEmail': 'a@school.edu'});
      expect(a.eventId, 'e1');
      expect(a.studentId, 's1');
      expect(a.checkedInAt, _time);
      expect(a.qrToken, 'AAAAAAAAAAAAAAAAAAAAAA');
      expect(a.studentEmail, 'a@school.edu');
    });

    test('an older record without an email has no email', () {
      expect(Attendance.fromMap(_valid()).studentEmail, isNull);
    });

    test('an email that is explicitly null has no email', () {
      expect(Attendance.fromMap({..._valid(), 'studentEmail': null}).studentEmail, isNull);
    });

    test('a blank eventId or studentId is rejected', () {
      for (final key in ['eventId', 'studentId']) {
        expect(
          () => Attendance.fromMap({..._valid(), key: '   '}),
          throwsFormatException,
          reason: key,
        );
      }
    });

    test('a missing qrToken is rejected', () {
      expect(() => Attendance.fromMap(_valid()..remove('qrToken')), throwsFormatException);
    });

    test('a checkedInAt that is not a date is rejected', () {
      expect(
        () => Attendance.fromMap({..._valid(), 'checkedInAt': '2026-12-01'}),
        throwsFormatException,
      );
    });

    test('an email that is not text is rejected', () {
      expect(
        () => Attendance.fromMap({..._valid(), 'studentEmail': 42}),
        throwsFormatException,
      );
    });
  });
}