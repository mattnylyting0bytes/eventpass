import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/app.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/qr/qr.dart';
import 'package:eventpass/qr/qr_publisher.dart';
import 'support/fake_admin_repository.dart';
import 'support/fake_auth.dart';
import 'support/fake_location.dart';
import 'support/fake_qr_repository.dart';
import 'support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);
final DateTime _during = _start.add(const Duration(hours: 2));

final Event _event = Event.fromMap('e1', {
  'name': 'Foundation Day',
  'lat': 8.15,
  'lng': 123.85,
  'radiusMeters': 100,
  'startsAt': _start,
  'endsAt': _end,
});

late FakeAttendanceRepository _attendance;
late FakeQrTokenRepository _qrRepo;
final List<DateTime?> _picks = [];

Future<DateTime?> _fakePicker(BuildContext context, DateTime initial) async =>
    _picks.removeAt(0);

Widget _fakeScanner(void Function(String raw) onScanned) => TextButton(
      key: const Key('scanGood'),
      onPressed: () => onScanned(
        buildQrPayload(eventId: 'e1', token: 'AAAAAAAAAAAAAAAAAAAAAA'),
      ),
      child: const Text('scan'),
    );

/// Starts the app. By default it waits until the saved-session check is done.
Future<void> _pumpApp(
  WidgetTester tester,
  FakeAuthRepository repo, {
  FakeAdminRepository? admins,
  bool settle = true,
}) async {
  _attendance = FakeAttendanceRepository();
  _qrRepo = FakeQrTokenRepository();
  _picks
    ..clear()
    ..addAll([DateTime(2026, 12, 1, 8), DateTime(2026, 12, 1, 17)]);
  final events = FakeEventRepository({'e1': _event});
  await tester.pumpWidget(EventPassApp(
    auth: AuthService(repo, session: repo),
    admins: admins ?? FakeAdminRepository(),
    events: events,
    attendance: _attendance,
    checkIn: CheckInService(
      events: events,
      attendance: _attendance,
    ),
    location: FakeLocationProvider(
      const LocationReading.ok(LatLng(8.1505, 123.85)),
    ),
    qrPublisherFor: (eventId) => QrPublisher(
      repository: _qrRepo,
      eventId: eventId,
      rotator: QrRotator(random: Random(1)),
    ),
    scannerBuilder: _fakeScanner,
    pickDateTime: _fakePicker,
    now: () => _during,
  ));
  if (settle) await tester.pumpAndSettle();
}

Future<void> _signIn(WidgetTester tester, {String password = 'correct-pass'}) async {
  await tester.enterText(find.byKey(const Key('email')), 'matt@school.edu');
  await tester.enterText(find.byKey(const Key('password')), password);
  await tester.tap(find.byKey(const Key('signInButton')));
  await tester.pumpAndSettle();
}

Future<void> _openEventList(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('openCheckInButton')));
  await tester.pumpAndSettle();
}

Future<void> _pickEvent(WidgetTester tester) async {
  await _openEventList(tester);
  await tester.tap(find.byKey(const Key('event_e1')));
  await tester.pumpAndSettle();
}

String? _fieldText(WidgetTester tester, String key) =>
    tester.widget<TextField>(find.byKey(Key(key))).controller?.text;

void main() {
  testWidgets('starts on the sign-in screen', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    expect(find.byKey(const Key('signInButton')), findsOneWidget);
  });

  testWidgets('shows a spinner while the saved session is being checked', (tester) async {
    final gate = Completer<AppUser?>();
    await _pumpApp(tester, FakeAuthRepository(restoreGate: gate), settle: false);
    await tester.pump();
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.byKey(const Key('signInButton')), findsNothing);

    gate.complete(null);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.byKey(const Key('signInButton')), findsOneWidget);
  });

  testWidgets('a saved student session goes straight to the home screen', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(
        restoredUser: const AppUser(uid: 'u1', email: 'matt@school.edu'),
      ),
    );
    expect(find.text('Welcome, matt@school.edu'), findsOneWidget);
    expect(find.byKey(const Key('signInButton')), findsNothing);
  });

  testWidgets('a saved admin session goes straight to the admin home', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(
        restoredUser: const AppUser(uid: 'u1', email: 'matt@school.edu'),
      ),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    expect(find.text('Admin: matt@school.edu'), findsOneWidget);
    expect(find.byKey(const Key('signInButton')), findsNothing);
  });

  testWidgets('a failure while checking the saved session shows the sign-in screen', (tester) async {
    await _pumpApp(tester, FakeAuthRepository(throwOnRestore: true));
    expect(find.byKey(const Key('signInButton')), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('signing out after a saved session returns to the sign-in screen', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(
        restoredUser: const AppUser(uid: 'u1', email: 'matt@school.edu'),
      ),
    );
    await tester.tap(find.byKey(const Key('signOutButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signInButton')), findsOneWidget);
  });

  testWidgets('wrong password stays on the sign-in screen', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    await _signIn(tester, password: 'nope');
    expect(find.byKey(const Key('signInButton')), findsOneWidget);
    expect(find.text('Welcome, matt@school.edu'), findsNothing);
  });

  testWidgets('successful sign-in shows the home screen', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    await _signIn(tester);
    expect(find.text('Welcome, matt@school.edu'), findsOneWidget);
    expect(find.byKey(const Key('signInButton')), findsNothing);
  });

  testWidgets('sign out returns to the sign-in screen', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('signOutButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signInButton')), findsOneWidget);
  });

  testWidgets('failed sign-out stays signed in and shows a message', (tester) async {
    await _pumpApp(tester, FakeAuthRepository(throwOnSignOut: true));
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('signOutButton')));
    await tester.pumpAndSettle();
    expect(find.text('Could not sign out. Please try again.'), findsOneWidget);
    expect(find.text('Welcome, matt@school.edu'), findsOneWidget);
  });

  testWidgets('home button opens the list of open events', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    await _signIn(tester);
    await _openEventList(tester);
    expect(find.text('Open events'), findsOneWidget);
    expect(find.text('Foundation Day'), findsOneWidget);
  });

  testWidgets('picking an event opens the check-in screen', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    await _signIn(tester);
    await _pickEvent(tester);
    expect(find.text('Scan the event QR code'), findsOneWidget);
  });

  testWidgets('scanning saves attendance with the signed-in user and email', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    await _signIn(tester);
    await _pickEvent(tester);
    await tester.tap(find.byKey(const Key('scanGood')));
    await tester.pumpAndSettle();
    expect(find.text('Checked in!'), findsOneWidget);
    expect(_attendance.saved.length, 1);
    expect(_attendance.saved.first.studentId, 'u1');
    expect(_attendance.saved.first.studentEmail, 'matt@school.edu');
  });

  testWidgets('going back from check-in returns to the list, then home', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    await _signIn(tester);
    await _pickEvent(tester);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Open events'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Welcome, matt@school.edu'), findsOneWidget);
  });

  testWidgets('student can see their check-in history', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    _attendance.saved.add(Attendance(
      eventId: 'e1',
      studentId: 'u1',
      checkedInAt: DateTime(2026, 11, 20, 9, 30),
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
    ));
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('openHistoryButton')));
    await tester.pumpAndSettle();
    expect(find.text('My history'), findsOneWidget);
    expect(find.text('1 event attended'), findsOneWidget);
    expect(find.text('Foundation Day'), findsOneWidget);
    expect(find.text('2026-11-20 09:30'), findsOneWidget);
  });

  testWidgets('student does not see the admin buttons', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());
    await _signIn(tester);
    expect(find.byKey(const Key('showQrButton')), findsNothing);
    expect(find.byKey(const Key('createEventButton')), findsNothing);
    expect(find.byKey(const Key('editEventButton')), findsNothing);
    expect(find.byKey(const Key('viewAttendanceButton')), findsNothing);
  });

  testWidgets('admin sees the admin home with its four buttons', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    await _signIn(tester);
    expect(find.text('Admin: matt@school.edu'), findsOneWidget);
    expect(find.byKey(const Key('showQrButton')), findsOneWidget);
    expect(find.byKey(const Key('createEventButton')), findsOneWidget);
    expect(find.byKey(const Key('editEventButton')), findsOneWidget);
    expect(find.byKey(const Key('viewAttendanceButton')), findsOneWidget);
    expect(find.byKey(const Key('openCheckInButton')), findsNothing);
    expect(find.byKey(const Key('openHistoryButton')), findsNothing);
  });

  testWidgets('QR button opens the list of all events', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('showQrButton')));
    await tester.pumpAndSettle();
    expect(find.text('All events'), findsOneWidget);
    expect(find.text('Foundation Day'), findsOneWidget);
  });

  testWidgets('picking an event in the admin list shows its QR', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('showQrButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event_e1')));
    await tester.pumpAndSettle();
    expect(find.text('Event QR code'), findsOneWidget);
    expect(_qrRepo.published.first.eventId, 'e1');
  });

  testWidgets('Create event button opens the form', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('createEventButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('saveEventButton')), findsOneWidget);
  });

  testWidgets('the event form can fill in the coordinates from the device location', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('createEventButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('useLocationButton')));
    await tester.pumpAndSettle();
    expect(_fieldText(tester, 'eventLatitude'), '8.150500');
    expect(_fieldText(tester, 'eventLongitude'), '123.850000');
  });

  testWidgets('an event created in the app shows up in the admin list', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('createEventButton')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('eventName')), 'Science Fair');
    await tester.enterText(find.byKey(const Key('eventLatitude')), '8.15');
    await tester.enterText(find.byKey(const Key('eventLongitude')), '123.85');
    await tester.tap(find.byKey(const Key('pickStartButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pickEndButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('saveEventButton')));
    await tester.pumpAndSettle();
    expect(find.text('Event created.'), findsOneWidget);

    await tester.tap(find.byKey(const Key('showQrButton')));
    await tester.pumpAndSettle();
    expect(find.text('Science Fair'), findsOneWidget);
    expect(find.text('Foundation Day'), findsOneWidget);
  });

  testWidgets('Edit event button opens the list of all events', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('editEventButton')));
    await tester.pumpAndSettle();
    expect(find.text('All events'), findsOneWidget);
    expect(find.text('Foundation Day'), findsOneWidget);
  });

  testWidgets('an event edited in the app shows its new name', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('editEventButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event_e1')));
    await tester.pumpAndSettle();
    expect(find.text('Edit event'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('eventName')), 'Foundation Day 2');
    await tester.tap(find.byKey(const Key('saveEventButton')));
    await tester.pumpAndSettle();
    expect(find.text('Event updated.'), findsOneWidget);
    expect(find.text('Admin: matt@school.edu'), findsOneWidget);

    await tester.tap(find.byKey(const Key('showQrButton')));
    await tester.pumpAndSettle();
    expect(find.text('Foundation Day 2'), findsOneWidget);
    expect(find.text('Foundation Day'), findsNothing);
  });

  testWidgets('admin can see who checked in to an event', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    _attendance.saved.add(Attendance(
      eventId: 'e1',
      studentId: 'student123456',
      checkedInAt: DateTime(2026, 11, 20, 9, 30),
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
      studentEmail: 'ana@school.edu',
    ));
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('viewAttendanceButton')));
    await tester.pumpAndSettle();
    expect(find.text('All events'), findsOneWidget);
    await tester.tap(find.byKey(const Key('event_e1')));
    await tester.pumpAndSettle();
    expect(find.text('ana@school.edu'), findsOneWidget);
    expect(find.text('1 checked in'), findsOneWidget);
  });

  testWidgets('admin sign out returns to the sign-in screen', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(),
      admins: FakeAdminRepository(adminUids: {'u1'}),
    );
    await _signIn(tester);
    await tester.tap(find.byKey(const Key('adminSignOutButton')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('signInButton')), findsOneWidget);
  });
}