import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/screens/attendance_list_screen.dart';
import 'package:eventpass/attendance/screens/category_report_screen.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/event_details_screen.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';
import 'package:eventpass/home/screens/student_home_screen.dart';

import 'support/fakes.dart';

class _FakeLocation implements LocationProvider {
  const _FakeLocation(this.reading);
  final LocationReading reading;

  @override
  Future<LocationReading> currentPosition() async => reading;
}

Event _makeEvent({
  required String id,
  required String name,
  required DateTime startsAt,
  required DateTime endsAt,
  String? category,
  String? dayLabel,
  String? sessionLabel,
}) => Event(
  id: id,
  name: name,
  center: const LatLng(14.5995, 120.9842),
  radiusMeters: 100,
  startsAt: startsAt,
  endsAt: endsAt,
  category: category,
  dayLabel: dayLabel,
  sessionLabel: sessionLabel,
);

void main() {
  final now = DateTime(2026, 12, 1, 8, 30);

  testWidgets('EventListScreen shows category progress when attendedEventIds provided', (
    tester,
  ) async {
    final e1 = _makeEvent(
      id: 'e1',
      name: 'Morning In',
      startsAt: now.subtract(const Duration(hours: 1)),
      endsAt: now.add(const Duration(hours: 1)),
      category: 'IT DAYS',
    );
    final e2 = _makeEvent(
      id: 'e2',
      name: 'Afternoon In',
      startsAt: now.add(const Duration(hours: 3)),
      endsAt: now.add(const Duration(hours: 5)),
      category: 'IT DAYS',
    );

    await tester.pumpWidget(
      MaterialApp(
        home: EventListScreen(
          events: FakeEventRepository({'e1': e1, 'e2': e2}),
          now: () => now,
          openOnly: false,
          attendedEventIds: const {'e1'},
          onSelect: (_, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 sessions · 1/2 attended'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
  });

  testWidgets('StudentHomeScreen shows Open now quick check-in CTA for open unattended event', (
    tester,
  ) async {
    final openEvent = _makeEvent(
      id: 'open1',
      name: 'Opening Ceremony',
      startsAt: now.subtract(const Duration(minutes: 15)),
      endsAt: now.add(const Duration(minutes: 45)),
    );
    final events = FakeEventRepository({'open1': openEvent});
    final attendance = FakeAttendanceRepository();
    Event? tappedEvent;

    await tester.pumpWidget(
      MaterialApp(
        home: StudentHomeScreen(
          user: const AppUser(uid: 's1', email: 's1@uni.edu'),
          onSignOut: () async {},
          checkInBuilder: (_) => const SizedBox.shrink(),
          historyBuilder: (_) => const SizedBox.shrink(),
          events: events,
          attendance: attendance,
          now: () => now,
          onSelectEvent: (_, e) {
            tappedEvent = e;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('quickCheckInCta')), findsOneWidget);
    expect(find.text('Opening Ceremony'), findsWidgets);

    await tester.tap(find.byKey(const Key('quickCheckInCta')));
    await tester.pump();
    expect(tappedEvent?.id, 'open1');
  });

  testWidgets('EventDetailsScreen shows live distance badge inside and outside geofence', (
    tester,
  ) async {
    final event = _makeEvent(
      id: 'e1',
      name: 'Tech Talk',
      startsAt: now.subtract(const Duration(minutes: 10)),
      endsAt: now.add(const Duration(minutes: 50)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: EventDetailsScreen(
          event: event,
          now: () => now,
          onCheckIn: () {},
          location: const _FakeLocation(
            LocationReading.ok(LatLng(14.5995, 120.9842)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('liveDistanceBadge')), findsOneWidget);
    expect(find.text('Inside geofence · 0 m away'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: EventDetailsScreen(
          event: event,
          now: () => now,
          onCheckIn: () {},
          location: const _FakeLocation(
            LocationReading.ok(LatLng(14.6020, 120.9842)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('liveDistanceBadge')), findsOneWidget);
    expect(find.textContaining('m outside area'), findsOneWidget);
  });

  testWidgets('AttendanceListScreen updates live when AttendanceStreamRepository emits', (
    tester,
  ) async {
    final event = _makeEvent(
      id: 'e1',
      name: 'Workshop',
      startsAt: now.subtract(const Duration(minutes: 10)),
      endsAt: now.add(const Duration(minutes: 50)),
    );
    final attendance = FakeAttendanceRepository();
    await attendance.save(
      Attendance(
        eventId: 'e1',
        studentId: 's1',
        studentEmail: 'alice@uni.edu',
        checkedInAt: now,
        qrToken: 'tok1',
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: AttendanceListScreen(event: event, attendance: attendance),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 checked in'), findsOneWidget);
    expect(find.text('alice@uni.edu'), findsOneWidget);

    await attendance.save(
      Attendance(
        eventId: 'e1',
        studentId: 's2',
        studentEmail: 'bob@uni.edu',
        checkedInAt: now.add(const Duration(seconds: 5)),
        qrToken: 'tok2',
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 checked in'), findsOneWidget);
    expect(find.text('bob@uni.edu'), findsOneWidget);
  });

  testWidgets('CategoryAttendanceReportScreen and buildCategoryAttendanceCsv aggregate sessions', (
    tester,
  ) async {
    final s1 = _makeEvent(
      id: 's1',
      name: 'IT DAYS - Day 1 AM',
      startsAt: now,
      endsAt: now.add(const Duration(hours: 2)),
      category: 'IT DAYS',
      dayLabel: 'Dec 1',
      sessionLabel: 'Morning In',
    );
    final s2 = _makeEvent(
      id: 's2',
      name: 'IT DAYS - Day 1 PM',
      startsAt: now.add(const Duration(hours: 4)),
      endsAt: now.add(const Duration(hours: 6)),
      category: 'IT DAYS',
      dayLabel: 'Dec 1',
      sessionLabel: 'Afternoon In',
    );
    final attendance = FakeAttendanceRepository();
    await attendance.save(
      Attendance(
        eventId: 's1',
        studentId: 'u1',
        studentEmail: 'alice@uni.edu',
        checkedInAt: now,
        qrToken: 'tok1',
      ),
    );
    await attendance.save(
      Attendance(
        eventId: 's2',
        studentId: 'u1',
        studentEmail: 'alice@uni.edu',
        checkedInAt: now.add(const Duration(hours: 4)),
        qrToken: 'tok2',
      ),
    );
    await attendance.save(
      Attendance(
        eventId: 's1',
        studentId: 'u2',
        studentEmail: 'bob@uni.edu',
        checkedInAt: now.add(const Duration(minutes: 5)),
        qrToken: 'tok3',
      ),
    );

    final csv = buildCategoryAttendanceCsv(
      [s1, s2],
      {
        's1': await attendance.listForEvent('s1'),
        's2': await attendance.listForEvent('s2'),
      },
    );
    expect(csv, contains('"student_email","student_id","attended_count","total_sessions","Dec 1 Morning In","Dec 1 Afternoon In"'));
    expect(csv, contains('"alice@uni.edu","u1","2","2","Yes","Yes"'));
    expect(csv, contains('"bob@uni.edu","u2","1","2","Yes","No"'));

    await tester.pumpWidget(
      MaterialApp(
        home: CategoryAttendanceReportScreen(
          category: 'IT DAYS',
          events: [s1, s2],
          attendance: attendance,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('2 students · 2 sessions'), findsOneWidget);
    expect(find.text('alice@uni.edu'), findsOneWidget);
    expect(find.text('2/2'), findsOneWidget);
    expect(find.text('bob@uni.edu'), findsOneWidget);
    expect(find.text('1/2'), findsOneWidget);
    expect(find.byKey(const Key('exportCategoryCsvButton')), findsOneWidget);
  });

  testWidgets('Missed attendance label appears on ended unattended events', (
    tester,
  ) async {
    final ended = _makeEvent(
      id: 'ended1',
      name: 'Morning Assembly',
      startsAt: now.subtract(const Duration(hours: 4)),
      endsAt: now.subtract(const Duration(hours: 2)),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: EventDetailsScreen(
          event: ended,
          now: () => now,
          onCheckIn: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Missed attendance'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: EventListScreen(
          events: FakeEventRepository({'ended1': ended}),
          now: () => now,
          openOnly: false,
          showMissedStatus: true,
          onSelect: (_, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('missedAttendanceBadge_ended1')), findsOneWidget);
    expect(find.text('Missed attendance'), findsOneWidget);
  });
}
