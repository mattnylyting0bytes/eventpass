import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/attendance/screens/check_in_screen.dart';
import 'package:eventpass/codes/screens/code_slips_screen.dart';
import 'package:eventpass/codes/single_use_code.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/events/event.dart';

import '../support/fake_location.dart';
import '../support/fake_single_use_code_repository.dart';
import '../support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);
final DateTime _during = _start.add(const Duration(hours: 2));
const LatLng _inside = LatLng(8.15, 123.85);

final Event _event = Event(
  id: 'e1',
  name: 'Foundation Day',
  center: _inside,
  radiusMeters: 100,
  startsAt: _start,
  endsAt: _end,
);

void main() {
  testWidgets('CodeSlipsScreen generates 10 slips and updates summary', (tester) async {
    final codes = FakeSingleUseCodeRepository();
    await tester.pumpWidget(MaterialApp(
      home: CodeSlipsScreen(
        event: _event,
        codes: codes,
        now: () => _during,
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('0 slips · 0 unused · 0 used'), findsOneWidget);

    await tester.tap(find.byKey(const Key('generate10Button')));
    await tester.pumpAndSettle();

    expect(find.text('10 slips · 10 unused · 0 used'), findsOneWidget);
    expect(find.byKey(const Key('copySlipsButton')), findsOneWidget);
  });

  testWidgets('CheckInScreen Enter Code + Buddy Mode records classmate attendance', (tester) async {
    final events = FakeEventRepository({'e1': _event});
    final attendance = FakeAttendanceRepository();
    final codes = FakeSingleUseCodeRepository()
      ..seed(SingleUseCode(code: 'ABCD2345', eventId: 'e1', createdAt: _start));

    await tester.pumpWidget(MaterialApp(
      home: CheckInScreen(
        eventId: 'e1',
        studentId: 'host1',
        studentEmail: 'host@school.edu',
        service: CheckInService(
          events: events,
          attendance: attendance,
          codes: codes,
        ),
        location: FakeLocationProvider(const LocationReading.ok(_inside)),
        now: () => _during,
        scannerBuilder: (_) => const SizedBox(),
      ),
    ));

    await tester.tap(find.byKey(const Key('modeCodeChip')));
    await tester.tap(find.byKey(const Key('buddyModeSwitch')));
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('classmateEmailField')),
      'nophone@school.edu',
    );
    await tester.enterText(
      find.byKey(const Key('singleUseCodeField')),
      'ABCD2345',
    );
    await tester.tap(find.byKey(const Key('submitCodeButton')));
    await tester.pumpAndSettle();

    expect(find.text('Checked in!'), findsOneWidget);
    expect(attendance.saved.single.studentEmail, 'nophone@school.edu');
    expect(attendance.saved.single.recordedByUid, 'host1');
  });
}
