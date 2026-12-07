import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';

Attendance _record(String studentId, DateTime at) => Attendance(
      eventId: 'e1',
      studentId: studentId,
      checkedInAt: at,
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
    );

final DateTime _base = DateTime.utc(2026, 12, 1, 9);

void main() {
  group('sortedByNewest', () {
    test('puts the newest check-in first', () {
      final first = _record('a', _base);
      final second = _record('b', _base.add(const Duration(minutes: 5)));
      final third = _record('c', _base.add(const Duration(minutes: 9)));
      expect(sortedByNewest([second, first, third]), [third, second, first]);
    });

    test('breaks ties by student id', () {
      final b = _record('b', _base);
      final a = _record('a', _base);
      expect(sortedByNewest([b, a]), [a, b]);
    });

    test('does not change the list it was given', () {
      final x = _record('x', _base);
      final y = _record('y', _base.add(const Duration(minutes: 1)));
      final input = [x, y];
      sortedByNewest(input);
      expect(input, [x, y]);
    });
  });
}