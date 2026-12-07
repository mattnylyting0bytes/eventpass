import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/screens/attendance_list_screen.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event.dart';
import '../support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);

final Event _event = Event(
  id: 'e1',
  name: 'Foundation Day',
  center: const LatLng(8.15, 123.85),
  radiusMeters: 100,
  startsAt: _start,
  endsAt: _end,
);

void main() {
  test('buildAttendanceCsv formats header and rows cleanly', () {
    final csv = buildAttendanceCsv([
      Attendance(
        eventId: 'e1',
        studentId: 's1',
        checkedInAt: _start,
        qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
        studentEmail: 'alice@school.edu',
      ),
    ]);
    expect(csv, contains('student_email,student_id,checked_in_at'));
    expect(csv, contains('"alice@school.edu","s1","2026-11-20T08:00:00.000Z"'));
  });

  testWidgets('search filters attendance list by email', (tester) async {
    final attendance = FakeAttendanceRepository();
    await attendance.save(Attendance(
      eventId: 'e1',
      studentId: 's1',
      checkedInAt: _start,
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
      studentEmail: 'alice@school.edu',
    ));
    await attendance.save(Attendance(
      eventId: 'e1',
      studentId: 's2',
      checkedInAt: _start.add(const Duration(minutes: 5)),
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
      studentEmail: 'bob@school.edu',
    ));

    await tester.pumpWidget(MaterialApp(
      home: AttendanceListScreen(event: _event, attendance: attendance),
    ));
    await tester.pumpAndSettle();

    expect(find.text('alice@school.edu'), findsOneWidget);
    expect(find.text('bob@school.edu'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('attendanceSearch')), 'bob');
    await tester.pumpAndSettle();

    expect(find.text('alice@school.edu'), findsNothing);
    expect(find.text('bob@school.edu'), findsOneWidget);
  });
}
