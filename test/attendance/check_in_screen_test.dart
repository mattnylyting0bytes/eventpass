import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/screens/check_in_screen.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/qr/qr.dart';
import '../support/fake_location.dart';
import '../support/fakes.dart';

class _SlowLocation implements LocationProvider {
  final Completer<LocationReading> gate = Completer<LocationReading>();

  @override
  Future<LocationReading> currentPosition() => gate.future;
}

void main() {
  final start = DateTime.utc(2026, 11, 20, 8);
  final end = DateTime.utc(2026, 11, 20, 17);
  final during = start.add(const Duration(hours: 2));
  final before = start.subtract(const Duration(minutes: 1));
  const token = 'AAAAAAAAAAAAAAAAAAAAAA';
  const inside = LatLng(8.1505, 123.85);
  const outside = LatLng(8.1550, 123.85);

  final event = Event.fromMap('e1', {
    'name': 'Foundation Day',
    'lat': 8.15,
    'lng': 123.85,
    'radiusMeters': 100,
    'startsAt': start,
    'endsAt': end,
  });

  late FakeAttendanceRepository attendance;

  Future<void> pump(
    WidgetTester tester,
    LocationProvider location, {
    String eventId = 'e1',
    DateTime Function()? now,
    bool rejectSave = false,
    bool alreadyCheckedIn = false,
  }) {
    attendance = FakeAttendanceRepository(rejectSave: rejectSave);
    if (alreadyCheckedIn) {
      attendance.saved.add(Attendance(
        eventId: eventId,
        studentId: 's1',
        checkedInAt: during,
        qrToken: token,
      ));
    }
    return tester.pumpWidget(MaterialApp(
      home: CheckInScreen(
        eventId: eventId,
        studentId: 's1',
        service: CheckInService(
          events: FakeEventRepository({'e1': event}),
          attendance: attendance,
        ),
        location: location,
        scannerBuilder: (onScanned) => Column(children: [
          TextButton(
            key: const Key('scanGood'),
            onPressed: () => onScanned(buildQrPayload(eventId: eventId, token: token)),
            child: const Text('good'),
          ),
          TextButton(
            key: const Key('scanOtherEvent'),
            onPressed: () => onScanned(buildQrPayload(eventId: 'zzz', token: token)),
            child: const Text('other'),
          ),
          TextButton(
            key: const Key('scanJunk'),
            onPressed: () => onScanned('hello'),
            child: const Text('junk'),
          ),
        ]),
        now: now ?? () => during,
      ),
    ));
  }

  Future<void> scan(WidgetTester tester, String key) async {
    await tester.tap(find.byKey(Key(key)));
    await tester.pumpAndSettle();
  }

  FakeLocationProvider okLocation() =>
      FakeLocationProvider(const LocationReading.ok(inside));

  testWidgets('shows the scanner and the instruction', (tester) async {
    await pump(tester, okLocation());
    expect(find.byKey(const Key('scanGood')), findsOneWidget);
    expect(find.text('Scan the event QR code'), findsOneWidget);
  });

  testWidgets('a valid scan inside the area shows success and saves the token', (tester) async {
    await pump(tester, okLocation());
    await scan(tester, 'scanGood');
    expect(find.text('Checked in!'), findsOneWidget);
    expect(attendance.saved.length, 1);
    expect(attendance.saved.first.qrToken, token);
  });

  testWidgets('outside the area shows a message and saves nothing', (tester) async {
    await pump(tester, FakeLocationProvider(const LocationReading.ok(outside)));
    await scan(tester, 'scanGood');
    expect(find.text('You are outside the event area.'), findsOneWidget);
    expect(attendance.saved, isEmpty);
  });

  testWidgets('event not started shows a message', (tester) async {
    await pump(tester, okLocation(), now: () => before);
    await scan(tester, 'scanGood');
    expect(find.text('This event is not open for check-in.'), findsOneWidget);
  });

  testWidgets('unknown event shows a message', (tester) async {
    await pump(tester, okLocation(), eventId: 'nope');
    await scan(tester, 'scanGood');
    expect(find.text('Event not found.'), findsOneWidget);
  });

  testWidgets('already checked in shows a message', (tester) async {
    await pump(tester, okLocation(), alreadyCheckedIn: true);
    await scan(tester, 'scanGood');
    expect(find.text('You already checked in.'), findsOneWidget);
    expect(attendance.saved.length, 1);
  });

  testWidgets('location permission denied shows a message and saves nothing', (tester) async {
    await pump(
      tester,
      FakeLocationProvider(const LocationReading.failed(LocationStatus.permissionDenied)),
    );
    await scan(tester, 'scanGood');
    expect(find.text('Location permission is needed to check in.'), findsOneWidget);
    expect(attendance.saved, isEmpty);
  });

  testWidgets('location services off shows a message', (tester) async {
    await pump(
      tester,
      FakeLocationProvider(const LocationReading.failed(LocationStatus.serviceDisabled)),
    );
    await scan(tester, 'scanGood');
    expect(find.text('Turn on location services and try again.'), findsOneWidget);
  });

  testWidgets('GPS failure shows a generic error', (tester) async {
    await pump(
      tester,
      FakeLocationProvider(const LocationReading.ok(inside), throwOnRead: true),
    );
    await scan(tester, 'scanGood');
    expect(find.text('Something went wrong. Please try again.'), findsOneWidget);
    expect(attendance.saved, isEmpty);
  });

  testWidgets('a QR for a different event shows a message and saves nothing', (tester) async {
    await pump(tester, okLocation());
    await scan(tester, 'scanOtherEvent');
    expect(find.text('This QR code is for a different event.'), findsOneWidget);
    expect(attendance.saved, isEmpty);
  });

  testWidgets('a QR that is not from EventPass shows a message', (tester) async {
    await pump(tester, okLocation());
    await scan(tester, 'scanJunk');
    expect(find.text('That is not an EventPass QR code.'), findsOneWidget);
    expect(attendance.saved, isEmpty);
  });

  testWidgets('a code the database rejects shows a message', (tester) async {
    await pump(tester, okLocation(), rejectSave: true);
    await scan(tester, 'scanGood');
    expect(
      find.text('The code was not accepted. Scan the current code and try again.'),
      findsOneWidget,
    );
    expect(attendance.saved, isEmpty);
  });

  testWidgets('reuses the location reading started when the screen opened', (tester) async {
    final location = okLocation();
    await pump(tester, location);
    expect(location.calls, 1);
    await scan(tester, 'scanGood');
    expect(location.calls, 1);
  });

  testWidgets('re-reads the location when the first reading is old', (tester) async {
    final location = okLocation();
    var clock = during;
    await pump(tester, location, now: () => clock);
    expect(location.calls, 1);
    clock = during.add(const Duration(seconds: 30));
    await scan(tester, 'scanGood');
    expect(location.calls, 2);
  });

  testWidgets('keeps scanning after a bad code', (tester) async {
    await pump(tester, okLocation());
    await scan(tester, 'scanJunk');
    await scan(tester, 'scanGood');
    expect(find.text('Checked in!'), findsOneWidget);
  });

  testWidgets('ignores extra scans while one is in progress', (tester) async {
    final slow = _SlowLocation();
    await pump(tester, slow);
    await tester.tap(find.byKey(const Key('scanGood')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('scanGood')));
    await tester.pump();
    slow.gate.complete(const LocationReading.ok(inside));
    await tester.pumpAndSettle();
    expect(attendance.saved.length, 1);
  });
}