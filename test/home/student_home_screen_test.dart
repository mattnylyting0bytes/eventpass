import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/home/screens/student_home_screen.dart';
import '../support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);
final DateTime _during = _start.add(const Duration(hours: 2));

void main() {
  const user = AppUser(uid: 'u1', email: 'student@school.edu');

  testWidgets('switches between Home, Events, History, and Profile tabs', (tester) async {
    final events = FakeEventRepository({
      'e1': Event(
        id: 'e1',
        name: 'Foundation Day',
        center: const LatLng(8.15, 123.85),
        radiusMeters: 100,
        startsAt: _start,
        endsAt: _end,
      ),
    });
    final attendance = FakeAttendanceRepository();
    await attendance.save(Attendance(
      eventId: 'e1',
      studentId: 'u1',
      checkedInAt: _during,
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
      studentEmail: 'student@school.edu',
    ));

    await tester.pumpWidget(MaterialApp(
      home: StudentHomeScreen(
        user: user,
        onSignOut: () async {},
        events: events,
        attendance: attendance,
        now: () => _during,
        checkInBuilder: (_) => const SizedBox(),
        historyBuilder: (_) => const SizedBox(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Welcome, student@school.edu'), findsOneWidget);
    expect(find.text('1'), findsOneWidget);

    await tester.tap(find.text('Events').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('event_e1')), findsOneWidget);

    await tester.tap(find.text('History').last);
    await tester.pumpAndSettle();
    expect(find.text('1 event attended'), findsOneWidget);

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('profileSignOutButton')), findsOneWidget);
  });
}
