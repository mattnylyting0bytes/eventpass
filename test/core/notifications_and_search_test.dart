import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/screens/history_screen.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/notifications.dart';
import 'package:eventpass/core/screens/notifications_screen.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';
import 'package:eventpass/home/screens/admin_home_screen.dart';
import '../support/fakes.dart';

void main() {
  final now = DateTime.utc(2026, 12, 9, 9, 0);

  final openEvent = Event(
    id: 'e1',
    name: 'Opening Assembly',
    center: const LatLng(8.15, 123.85),
    radiusMeters: 100,
    startsAt: now.subtract(const Duration(hours: 1)),
    endsAt: now.add(const Duration(hours: 1)),
  );

  final cancelledEvent = Event(
    id: 'e2',
    name: 'Cancelled Seminar',
    center: const LatLng(8.15, 123.85),
    radiusMeters: 100,
    startsAt: now.add(const Duration(hours: 2)),
    endsAt: now.add(const Duration(hours: 4)),
    cancelled: true,
  );

  group('Notifications', () {
    test('buildStudentNotifications surfaces open and cancelled events', () {
      final items = buildStudentNotifications(
        [openEvent, cancelledEvent],
        const <String>{},
        now,
      );
      expect(items, hasLength(2));
      expect(items[0].title, 'Open for check-in');
      expect(items[1].title, 'Event cancelled');
      expect(items[1].isAlert, isTrue);
    });

    testWidgets('NotificationsScreen renders empty state and items',
        (tester) async {
      await tester.pumpWidget(const MaterialApp(
        home: NotificationsScreen(items: []),
      ));
      expect(find.text('No notifications right now.'), findsOneWidget);

      final items = buildAdminNotifications([openEvent, cancelledEvent], now);
      await tester.pumpWidget(MaterialApp(
        home: NotificationsScreen(items: items),
      ));
      expect(find.text('Active event'), findsOneWidget);
      expect(find.text('Cancelled event'), findsOneWidget);
    });

    testWidgets('AdminHomeScreen hides notification badge after opening',
        (tester) async {
      final repo = FakeEventRepository({'e1': openEvent});
      await tester.pumpWidget(MaterialApp(
        home: AdminHomeScreen(
          user: const AppUser(uid: 'a1', email: 'admin@school.edu'),
          onSignOut: () async {},
          qrBuilder: (_) => const SizedBox.shrink(),
          createEventBuilder: (_) => const SizedBox.shrink(),
          editEventBuilder: (_) => const SizedBox.shrink(),
          attendanceBuilder: (_) => const SizedBox.shrink(),
          events: repo,
          now: () => now,
        ),
      ));
      await tester.pumpAndSettle();

      Badge badgeBefore = tester.widget<Badge>(find.byType(Badge));
      expect(badgeBefore.isLabelVisible, isTrue);

      await tester.tap(find.byKey(const Key('notificationsButton')));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      Badge badgeAfter = tester.widget<Badge>(find.byType(Badge));
      expect(badgeAfter.isLabelVisible, isFalse);
    });
  });

  group('Search on EventListScreen and HistoryScreen', () {
    testWidgets('EventListScreen filters events by search query',
        (tester) async {
      final repo = FakeEventRepository({
        'e1': openEvent,
        'e2': cancelledEvent,
      });

      await tester.pumpWidget(MaterialApp(
        home: EventListScreen(
          events: repo,
          now: () => now,
          openOnly: false,
          onSelect: (_, _) {},
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Opening Assembly'), findsOneWidget);
      expect(find.text('Cancelled Seminar'), findsOneWidget);

      await tester.enterText(find.byKey(const Key('eventSearch')), 'Opening');
      await tester.pumpAndSettle();

      expect(find.text('Opening Assembly'), findsOneWidget);
      expect(find.text('Cancelled Seminar'), findsNothing);
    });

    testWidgets('HistoryScreen filters attended events by search query',
        (tester) async {
      final events = FakeEventRepository({
        'e1': openEvent,
        'e2': cancelledEvent,
      });
      final attendance = FakeAttendanceRepository();
      await attendance.save(
        Attendance(
          eventId: 'e1',
          studentId: 's1',
          checkedInAt: now,
          qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
        ),
      );
      await attendance.save(
        Attendance(
          eventId: 'e2',
          studentId: 's1',
          checkedInAt: now.add(const Duration(minutes: 5)),
          qrToken: 'BBBBBBBBBBBBBBBBBBBBBB',
        ),
      );

      await tester.pumpWidget(MaterialApp(
        home: HistoryScreen(
          studentId: 's1',
          attendance: attendance,
          events: events,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Opening Assembly'), findsOneWidget);
      expect(find.text('Cancelled Seminar'), findsOneWidget);

      await tester.enterText(
          find.byKey(const Key('historySearch')), 'Cancelled');
      await tester.pumpAndSettle();

      expect(find.text('Opening Assembly'), findsNothing);
      expect(find.text('Cancelled Seminar'), findsOneWidget);
    });
  });
}
