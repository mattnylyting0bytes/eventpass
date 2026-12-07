import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/check_in.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/codes/single_use_code.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event.dart';

import '../support/fake_single_use_code_repository.dart';
import '../support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);
final DateTime _during = _start.add(const Duration(hours: 2));
const LatLng _inside = LatLng(8.15, 123.85);
const LatLng _outside = LatLng(9.0, 124.0);

Event _event({bool cancelled = false}) => Event(
      id: 'e1',
      name: 'Foundation Day',
      center: _inside,
      radiusMeters: 100,
      startsAt: _start,
      endsAt: _end,
      cancelled: cancelled,
    );

void main() {
  test('checkInWithCode redeems a valid slip once and rejects reuse', () async {
    final events = FakeEventRepository({'e1': _event()});
    final attendance = FakeAttendanceRepository();
    final codes = FakeSingleUseCodeRepository()
      ..seed(SingleUseCode(code: 'ABCD2345', eventId: 'e1', createdAt: _start));
    final service = CheckInService(
      events: events,
      attendance: attendance,
      codes: codes,
    );

    final first = await service.checkInWithCode(
      eventId: 'e1',
      studentId: 's1',
      code: 'abcd2345',
      position: _inside,
      now: _during,
      studentEmail: 's1@school.edu',
    );
    expect(first, CheckInResult.success);
    expect(attendance.saved.single.checkInMethod, 'code');

    final reuse = await service.checkInWithCode(
      eventId: 'e1',
      studentId: 's2',
      code: 'ABCD2345',
      position: _inside,
      now: _during,
      studentEmail: 's2@school.edu',
    );
    expect(reuse, CheckInResult.codeAlreadyUsed);
  });

  test('checkInWithCode rejects malformed or unknown code', () async {
    final events = FakeEventRepository({'e1': _event()});
    final attendance = FakeAttendanceRepository();
    final codes = FakeSingleUseCodeRepository();
    final service = CheckInService(
      events: events,
      attendance: attendance,
      codes: codes,
    );

    expect(
      await service.checkInWithCode(
        eventId: 'e1',
        studentId: 's1',
        code: 'bad',
        position: _inside,
        now: _during,
      ),
      CheckInResult.invalidCode,
    );
    expect(
      await service.checkInWithCode(
        eventId: 'e1',
        studentId: 's1',
        code: 'WXYZ2345',
        position: _inside,
        now: _during,
      ),
      CheckInResult.invalidCode,
    );
  });

  test('checkInBuddy records classmate attendance with recordedByUid and blocks duplicates', () async {
    final events = FakeEventRepository({'e1': _event()});
    final attendance = FakeAttendanceRepository();
    final codes = FakeSingleUseCodeRepository()
      ..seed(SingleUseCode(code: 'ABCD2345', eventId: 'e1', createdAt: _start))
      ..seed(SingleUseCode(code: 'EFGH6789', eventId: 'e1', createdAt: _start));
    final service = CheckInService(
      events: events,
      attendance: attendance,
      codes: codes,
    );

    final badEmail = await service.checkInBuddy(
      eventId: 'e1',
      recordedByUid: 'host1',
      classmateEmail: 'not-an-email',
      singleUseCode: 'ABCD2345',
      position: _inside,
      now: _during,
    );
    expect(badEmail, CheckInResult.invalidEmail);

    final outOfRange = await service.checkInBuddy(
      eventId: 'e1',
      recordedByUid: 'host1',
      classmateEmail: 'buddy@school.edu',
      singleUseCode: 'ABCD2345',
      position: _outside,
      now: _during,
    );
    expect(outOfRange, CheckInResult.outsideGeofence);

    final ok = await service.checkInBuddy(
      eventId: 'e1',
      recordedByUid: 'host1',
      classmateEmail: 'Buddy@School.edu',
      singleUseCode: 'ABCD2345',
      position: _inside,
      now: _during,
    );
    expect(ok, CheckInResult.success);
    expect(attendance.saved.single.studentEmail, 'buddy@school.edu');
    expect(attendance.saved.single.recordedByUid, 'host1');
    expect(attendance.saved.single.checkInMethod, 'code');

    final dup = await service.checkInBuddy(
      eventId: 'e1',
      recordedByUid: 'host2',
      classmateEmail: 'buddy@school.edu',
      singleUseCode: 'EFGH6789',
      position: _inside,
      now: _during,
    );
    expect(dup, CheckInResult.alreadyCheckedIn);
  });
}
