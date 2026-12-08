import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/event_details_screen.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';
import 'package:eventpass/home/screens/student_home_screen.dart';

import '../support/fakes.dart';

final DateTime _now = DateTime.utc(2026, 11, 20, 10);

Event _event() => Event(
      id: 'e1',
      name: 'Foundation Day',
      center: const LatLng(8.15, 123.85),
      radiusMeters: 100,
      startsAt: _now.subtract(const Duration(hours: 1)),
      endsAt: _now.add(const Duration(hours: 2)),
    );

void main() {
  testWidgets('StudentHomeScreen shows Done attendance on attended event card', (tester) async {
    final events = FakeEventRepository({'e1': _event()});
    final attendance = FakeAttendanceRepository();
    await attendance.save(Attendance(
      eventId: 'e1',
      studentId: 'u1',
      checkedInAt: _now,
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
    ));

    await tester.pumpWidget(MaterialApp(
      home: StudentHomeScreen(
        user: const AppUser(uid: 'u1', email: 'student@school.edu'),
        onSignOut: () async {},
        events: events,
        attendance: attendance,
        now: () => _now,
        checkInBuilder: (_) => const SizedBox(),
        historyBuilder: (_) => const SizedBox(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('doneAttendanceBadge_e1')), findsOneWidget);
    expect(find.text('Done attendance'), findsOneWidget);
  });

  testWidgets('EventListScreen shows Done attendance for attended event', (tester) async {
    final events = FakeEventRepository({'e1': _event()});
    await tester.pumpWidget(MaterialApp(
      home: EventListScreen(
        events: events,
        now: () => _now,
        attendedEventIds: const {'e1'},
        onSelect: (_, _) {},
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('doneAttendanceBadge_e1')), findsOneWidget);
    expect(find.text('Done attendance'), findsOneWidget);
  });

  testWidgets('EventDetailsScreen shows Done attendance badge and banner when alreadyAttended', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: EventDetailsScreen(
        event: _event(),
        now: () => _now,
        alreadyAttended: true,
        onCheckIn: () {},
      ),
    ));

    expect(find.byKey(const Key('eventStatusBadge')), findsOneWidget);
    expect(find.byKey(const Key('doneAttendanceBanner')), findsOneWidget);
    expect(find.text('Done attendance'), findsNWidgets(2));
    expect(find.byKey(const Key('checkInCtaButton')), findsNothing);
  });
}
