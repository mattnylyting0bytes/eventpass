import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/check_in.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/core/geofence.dart';
import '../support/fakes.dart';

final DateTime _now = DateTime.utc(2026, 12, 1, 9);

final Event _event = Event.fromMap('e1', {
  'name': 'Foundation Day',
  'lat': 8.15,
  'lng': 123.85,
  'radiusMeters': 100,
  'startsAt': _now.subtract(const Duration(hours: 1)),
  'endsAt': _now.add(const Duration(hours: 1)),
});

Future<FakeAttendanceRepository> _checkIn({String? email}) async {
  final attendance = FakeAttendanceRepository();
  final service = CheckInService(
    events: FakeEventRepository({'e1': _event}),
    attendance: attendance,
  );
  final result = await service.checkIn(
    eventId: 'e1',
    studentId: 's1',
    qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
    position: const LatLng(8.15, 123.85),
    now: _now,
    studentEmail: email,
  );
  expect(result, CheckInResult.success);
  return attendance;
}

void main() {
  test('the email is saved with the record', () async {
    final attendance = await _checkIn(email: 'a@school.edu');
    expect(attendance.saved.single.studentEmail, 'a@school.edu');
  });

  test('no email means none is saved', () async {
    final attendance = await _checkIn();
    expect(attendance.saved.single.studentEmail, isNull);
  });

  test('a blank email counts as none', () async {
    final attendance = await _checkIn(email: '   ');
    expect(attendance.saved.single.studentEmail, isNull);
  });

  test('the email is trimmed', () async {
    final attendance = await _checkIn(email: '  a@school.edu ');
    expect(attendance.saved.single.studentEmail, 'a@school.edu');
  });
}