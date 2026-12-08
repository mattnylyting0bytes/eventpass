import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/attendance/screens/attendance_list_screen.dart';
import 'package:eventpass/attendance/screens/check_in_screen.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/auth/screens/sign_in_screen.dart';
import 'package:eventpass/auth/screens/sign_up_screen.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/admin_event_details_screen.dart';
import 'package:eventpass/qr/qr.dart';

import 'support/fake_auth.dart';
import 'support/fake_location.dart';
import 'support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);
final DateTime _during = _start.add(const Duration(hours: 2));

Event _event({bool cancelled = false}) => Event(
      id: 'e1',
      name: 'Foundation Day',
      center: const LatLng(8.15, 123.85),
      radiusMeters: 100,
      startsAt: _start,
      endsAt: _end,
      cancelled: cancelled,
    );

void main() {
  testWidgets('SignInScreen password eye icon toggles obscureText', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SignInScreen(
        auth: AuthService(FakeAuthRepository()),
        onSignedIn: (_) {},
      ),
    ));

    expect(
      tester.widget<TextField>(find.byKey(const Key('password'))).obscureText,
      isTrue,
    );

    await tester.tap(find.byKey(const Key('togglePasswordVisibility')));
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byKey(const Key('password'))).obscureText,
      isFalse,
    );
  });

  testWidgets('SignUpScreen eye icons toggle password and confirm fields', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: SignUpScreen(
        auth: AuthService(FakeAuthRepository()),
        onSignedIn: (_) {},
      ),
    ));

    await tester.tap(find.byKey(const Key('toggleSignUpPasswordVisibility')));
    await tester.tap(find.byKey(const Key('toggleSignUpConfirmVisibility')));
    await tester.pump();

    expect(
      tester.widget<TextField>(find.byKey(const Key('signUpPassword'))).obscureText,
      isFalse,
    );
    expect(
      tester.widget<TextField>(find.byKey(const Key('signUpConfirm'))).obscureText,
      isFalse,
    );
  });

  testWidgets('CheckInScreen shows outcome card and Scan again returns to scanner', (tester) async {
    final events = FakeEventRepository({'e1': _event()});
    final attendance = FakeAttendanceRepository();
    await tester.pumpWidget(MaterialApp(
      home: CheckInScreen(
        eventId: 'e1',
        studentId: 's1',
        service: CheckInService(events: events, attendance: attendance),
        location: FakeLocationProvider(
          const LocationReading.ok(LatLng(9.0, 124.0)),
        ),
        now: () => _during,
        scannerBuilder: (onScanned) => TextButton(
          key: const Key('scanGood'),
          onPressed: () => onScanned(
            buildQrPayload(eventId: 'e1', token: 'AAAAAAAAAAAAAAAAAAAAAA'),
          ),
          child: const Text('scan'),
        ),
      ),
    ));

    await tester.tap(find.byKey(const Key('scanGood')));
    await tester.pumpAndSettle();

    expect(find.text('Outside geofence'), findsOneWidget);
    expect(find.text('You are outside the event area.'), findsOneWidget);
    expect(find.byKey(const Key('scanAgainButton')), findsOneWidget);

    await tester.tap(find.byKey(const Key('scanAgainButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('scanGood')), findsOneWidget);
  });

  testWidgets('AdminEventDetailsScreen triggers QR, attendance, and edit callbacks', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var qrTapped = false;
    var attendanceTapped = false;
    var editTapped = false;

    await tester.pumpWidget(MaterialApp(
      home: AdminEventDetailsScreen(
        event: _event(),
        now: () => _during,
        onShowQr: () => qrTapped = true,
        onViewAttendance: () => attendanceTapped = true,
        onEditEvent: () async => editTapped = true,
      ),
    ));

    await tester.tap(find.byKey(const Key('hubShowQrButton')));
    await tester.tap(find.byKey(const Key('hubAttendanceButton')));
    await tester.tap(find.byKey(const Key('hubEditEventButton')));
    await tester.pump();

    expect(qrTapped, isTrue);
    expect(attendanceTapped, isTrue);
    expect(editTapped, isTrue);
  });

  testWidgets('AttendanceListScreen auto-refresh toggle reloads every 10s', (tester) async {
    final repo = FakeAttendanceRepository();
    await repo.save(Attendance(
      eventId: 'e1',
      studentId: 's1',
      checkedInAt: _during,
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
      studentEmail: 'first@school.edu',
    ));

    await tester.pumpWidget(MaterialApp(
      home: AttendanceListScreen(event: _event(), attendance: repo),
    ));
    await tester.pumpAndSettle();
    expect(find.text('1 checked in'), findsOneWidget);

    await tester.tap(find.byKey(const Key('autoRefreshToggle')));
    await tester.pump();

    await repo.save(Attendance(
      eventId: 'e1',
      studentId: 's2',
      checkedInAt: _during.add(const Duration(seconds: 5)),
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
      studentEmail: 'second@school.edu',
    ));

    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    expect(find.text('2 checked in'), findsOneWidget);
  });
}
