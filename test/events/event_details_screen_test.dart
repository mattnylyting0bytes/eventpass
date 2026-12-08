import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/event_details_screen.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);
final DateTime _during = _start.add(const Duration(hours: 2));

Event _event({bool cancelled = false}) => Event(
      id: 'e1',
      name: 'Foundation Day',
      center: const LatLng(8.15, 123.85),
      radiusMeters: 150,
      startsAt: _start,
      endsAt: _end,
      cancelled: cancelled,
    );

void main() {
  testWidgets('open event enables Scan QR to check in', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var tapped = false;
    await tester.pumpWidget(MaterialApp(
      home: EventDetailsScreen(
        event: _event(),
        now: () => _during,
        onCheckIn: () => tapped = true,
      ),
    ));

    expect(find.text('Foundation Day'), findsNWidgets(2));
    expect(find.text('Open now'), findsOneWidget);
    expect(find.text('150 m'), findsOneWidget);

    await tester.tap(find.byKey(const Key('checkInCtaButton')));
    expect(tapped, isTrue);
  });

  testWidgets('cancelled event hides check-in CTA and shows banner', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(MaterialApp(
      home: EventDetailsScreen(
        event: _event(cancelled: true),
        now: () => _during,
        onCheckIn: () {},
      ),
    ));

    expect(find.byKey(const Key('eventStatusBadge')), findsOneWidget);
    expect(find.text('This event was cancelled.'), findsOneWidget);
    expect(find.byKey(const Key('checkInCtaButton')), findsNothing);
  });
}
