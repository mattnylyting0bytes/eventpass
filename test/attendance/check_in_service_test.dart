import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/check_in.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/core/geofence.dart';
import '../support/fakes.dart';

void main() {
  final start = DateTime.utc(2026, 11, 20, 8);
  final end = DateTime.utc(2026, 11, 20, 17);
  final during = start.add(const Duration(hours: 2));
  final before = start.subtract(const Duration(minutes: 1));
  const inside = LatLng(8.1505, 123.85);
  const outside = LatLng(8.1550, 123.85);
  const token = 'AAAAAAAAAAAAAAAAAAAAAA';

  final event = Event.fromMap('e1', {
    'name': 'Foundation Day',
    'lat': 8.15,
    'lng': 123.85,
    'radiusMeters': 100,
    'startsAt': start,
    'endsAt': end,
  });

  late FakeAttendanceRepository attendance;
  late CheckInService service;

  setUp(() {
    attendance = FakeAttendanceRepository();
    service = CheckInService(
      events: FakeEventRepository({'e1': event}),
      attendance: attendance,
    );
  });

  test('success saves one attendance record with the token', () async {
    final result = await service.checkIn(
        eventId: 'e1', studentId: 's1', qrToken: token, position: inside, now: during);
    expect(result, CheckInResult.success);
    expect(attendance.saved.length, 1);
    expect(attendance.saved.first.studentId, 's1');
    expect(attendance.saved.first.eventId, 'e1');
    expect(attendance.saved.first.checkedInAt, during);
    expect(attendance.saved.first.qrToken, token);
  });

  test('outside geofence saves nothing', () async {
    final result = await service.checkIn(
        eventId: 'e1', studentId: 's1', qrToken: token, position: outside, now: during);
    expect(result, CheckInResult.outsideGeofence);
    expect(attendance.saved, isEmpty);
  });

  test('event not active saves nothing', () async {
    final result = await service.checkIn(
        eventId: 'e1', studentId: 's1', qrToken: token, position: inside, now: before);
    expect(result, CheckInResult.eventNotActive);
    expect(attendance.saved, isEmpty);
  });

  test('unknown event returns eventNotFound', () async {
    final result = await service.checkIn(
        eventId: 'nope', studentId: 's1', qrToken: token, position: inside, now: during);
    expect(result, CheckInResult.eventNotFound);
    expect(attendance.saved, isEmpty);
  });

  test('second check-in returns alreadyCheckedIn', () async {
    await service.checkIn(
        eventId: 'e1', studentId: 's1', qrToken: token, position: inside, now: during);
    final result = await service.checkIn(
        eventId: 'e1', studentId: 's1', qrToken: token, position: inside, now: during);
    expect(result, CheckInResult.alreadyCheckedIn);
    expect(attendance.saved.length, 1);
  });

  test('blank studentId throws ArgumentError', () {
    expect(
      () => service.checkIn(
          eventId: 'e1', studentId: '  ', qrToken: token, position: inside, now: during),
      throwsArgumentError,
    );
  });

  test('blank eventId throws ArgumentError', () {
    expect(
      () => service.checkIn(
          eventId: '', studentId: 's1', qrToken: token, position: inside, now: during),
      throwsArgumentError,
    );
  });

  test('malformed token throws ArgumentError', () {
    expect(
      () => service.checkIn(
          eventId: 'e1', studentId: 's1', qrToken: 'short', position: inside, now: during),
      throwsArgumentError,
    );
  });

  test('a database rejection returns rejected and saves nothing', () async {
    final rejecting = FakeAttendanceRepository(rejectSave: true);
    final s = CheckInService(
      events: FakeEventRepository({'e1': event}),
      attendance: rejecting,
    );
    final result = await s.checkIn(
        eventId: 'e1', studentId: 's1', qrToken: token, position: inside, now: during);
    expect(result, CheckInResult.rejected);
    expect(rejecting.saved, isEmpty);
  });
}