import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';
import 'package:eventpass/home/screens/student_home_screen.dart';

import '../support/fakes.dart';

final DateTime _now = DateTime.utc(2026, 11, 20, 10);

void main() {
  testWidgets('StudentHomeScreen shows newly created event in real time', (tester) async {
    final events = FakeEventRepository({});
    final attendance = FakeAttendanceRepository();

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

    expect(find.text('No events are open right now.'), findsOneWidget);

    await events.createEvent(NewEvent.parse(
      name: 'Live Assembly',
      latitude: '8.15',
      longitude: '123.85',
      radiusMeters: '100',
      startsAt: _now.subtract(const Duration(minutes: 10)),
      endsAt: _now.add(const Duration(hours: 2)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Live Assembly'), findsOneWidget);
  });

  testWidgets('Student Events tab shows upcoming events and hides cancelled events', (tester) async {
    final events = FakeEventRepository({
      'open1': Event(
        id: 'open1',
        name: 'Open Event',
        center: const LatLng(8.15, 123.85),
        radiusMeters: 100,
        startsAt: _now.subtract(const Duration(hours: 1)),
        endsAt: _now.add(const Duration(hours: 2)),
      ),
      'future1': Event(
        id: 'future1',
        name: 'Tomorrow Event',
        center: const LatLng(8.15, 123.85),
        radiusMeters: 100,
        startsAt: _now.add(const Duration(hours: 5)),
        endsAt: _now.add(const Duration(hours: 7)),
      ),
      'cancelled1': Event(
        id: 'cancelled1',
        name: 'Cancelled Event',
        center: const LatLng(8.15, 123.85),
        radiusMeters: 100,
        startsAt: _now.subtract(const Duration(hours: 1)),
        endsAt: _now.add(const Duration(hours: 2)),
        cancelled: true,
      ),
    });

    await tester.pumpWidget(MaterialApp(
      home: StudentHomeScreen(
        user: const AppUser(uid: 'u1', email: 'student@school.edu'),
        onSignOut: () async {},
        events: events,
        attendance: FakeAttendanceRepository(),
        now: () => _now,
        checkInBuilder: (_) => const SizedBox(),
        historyBuilder: (_) => const SizedBox(),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Events').last);
    await tester.pumpAndSettle();

    expect(find.text('Open Event'), findsOneWidget);
    expect(find.text('Tomorrow Event'), findsOneWidget);
    expect(find.text('Cancelled Event'), findsNothing);
  });

  testWidgets('EventListScreen updates in real time when a new event is created', (tester) async {
    final events = FakeEventRepository({});
    await tester.pumpWidget(MaterialApp(
      home: EventListScreen(
        events: events,
        now: () => _now,
        onSelect: (_, _) {},
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('No events are open right now.'), findsOneWidget);

    await events.createEvent(NewEvent.parse(
      name: 'Fresh Seminar',
      latitude: '8.15',
      longitude: '123.85',
      radiusMeters: '100',
      startsAt: _now.subtract(const Duration(minutes: 5)),
      endsAt: _now.add(const Duration(hours: 1)),
    ));
    await tester.pumpAndSettle();

    expect(find.text('Fresh Seminar'), findsOneWidget);
  });
}
