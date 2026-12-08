import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/core/theme.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/event_details_screen.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/home/screens/profile_screen.dart';
import 'package:eventpass/home/screens/student_home_screen.dart';

import '../support/fake_auth.dart';
import '../support/fakes.dart';

final DateTime _now = DateTime.utc(2026, 11, 20, 10);

Event _event({
  String id = 'e1',
  String name = 'Foundation Day',
  int startOffsetHours = -1,
  int endOffsetHours = 2,
  bool cancelled = false,
}) =>
    Event(
      id: id,
      name: name,
      center: const LatLng(8.15, 123.85),
      radiusMeters: 150,
      startsAt: _now.add(Duration(hours: startOffsetHours)),
      endsAt: _now.add(Duration(hours: endOffsetHours)),
      cancelled: cancelled,
    );

void main() {
  testWidgets('EventDetailsScreen shows geofence, schedule, and check-in button when open',
      (tester) async {
    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: EventDetailsScreen(
        event: _event(),
        now: () => _now,
        onCheckIn: () => tapped = true,
      ),
    ));
    expect(find.text('150 m'), findsOneWidget);
    expect(find.text('Open now'), findsOneWidget);
    await tester.tap(find.byKey(const Key('checkInCtaButton')));
    expect(tapped, isTrue);
  });

  testWidgets('EventDetailsScreen shows Cancelled banner and hides check-in CTA',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: EventDetailsScreen(
        event: _event(cancelled: true),
        now: () => _now,
        onCheckIn: () {},
      ),
    ));
    expect(find.text('Cancelled'), findsOneWidget);
    expect(find.text('This event was cancelled.'), findsOneWidget);
    expect(find.byKey(const Key('checkInCtaButton')), findsNothing);
  });

  testWidgets('ProfileScreen displays email, role, and triggers sign out',
      (tester) async {
    var signedOut = false;
    final repo = FakeAuthRepository();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: ProfileScreen(
        user: const AppUser(uid: 'u1', email: 'matt@school.edu'),
        roleLabel: 'Student',
        auth: AuthService(repo),
        onSignOut: () async => signedOut = true,
      ),
    ));
    expect(find.text('matt@school.edu'), findsOneWidget);
    expect(find.text('Student'), findsOneWidget);
    await tester.tap(find.byKey(const Key('profileSignOutButton')));
    await tester.pumpAndSettle();
    expect(signedOut, isTrue);
  });

  testWidgets('StudentHomeScreen filters open vs upcoming events and switches tabs',
      (tester) async {
    final events = FakeEventRepository({
      'e1': _event(id: 'e1', name: 'Open Event', startOffsetHours: -1, endOffsetHours: 2),
      'e2': _event(id: 'e2', name: 'Future Event', startOffsetHours: 3, endOffsetHours: 5),
    });
    final attendance = FakeAttendanceRepository();
    await tester.pumpWidget(MaterialApp(
      theme: AppTheme.dark(),
      home: StudentHomeScreen(
        user: const AppUser(uid: 'u1', email: 'matt@school.edu'),
        onSignOut: () async {},
        checkInBuilder: (_) => const SizedBox(),
        historyBuilder: (_) => const SizedBox(),
        events: events,
        attendance: attendance,
        now: () => _now,
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Open Event'), findsOneWidget);
    expect(find.text('Future Event'), findsNothing);

    await tester.tap(find.text('Upcoming'));
    await tester.pumpAndSettle();
    expect(find.text('Future Event'), findsOneWidget);
    expect(find.text('Open Event'), findsNothing);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    expect(find.text('Student'), findsOneWidget);
  });
}
