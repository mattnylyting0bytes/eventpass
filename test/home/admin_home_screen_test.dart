import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/home/screens/admin_home_screen.dart';
import '../support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);
final DateTime _during = _start.add(const Duration(hours: 2));

void main() {
  const admin = AppUser(uid: 'a1', email: 'admin@school.edu');

  testWidgets('shows NavigationRail on wide screens and event counts', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final events = FakeEventRepository({
      'e1': Event(
        id: 'e1',
        name: 'Open Event',
        center: const LatLng(8.15, 123.85),
        radiusMeters: 100,
        startsAt: _start,
        endsAt: _end,
      ),
      'e2': Event(
        id: 'e2',
        name: 'Cancelled Event',
        center: const LatLng(8.15, 123.85),
        radiusMeters: 100,
        startsAt: _start,
        endsAt: _end,
        cancelled: true,
      ),
    });

    await tester.pumpWidget(MaterialApp(
      home: AdminHomeScreen(
        user: admin,
        onSignOut: () async {},
        events: events,
        now: () => _during,
        qrBuilder: (_) => const SizedBox(),
        createEventBuilder: (_) => const SizedBox(),
        editEventBuilder: (_) => const SizedBox(),
        attendanceBuilder: (_) => const SizedBox(),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byType(NavigationRail), findsOneWidget);
    expect(find.text('2'), findsOneWidget);
    expect(find.text('1'), findsNWidgets(2));
  });
}
