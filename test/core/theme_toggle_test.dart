import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/app.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/auth/auth.dart';
import 'package:eventpass/auth/auth_service.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/qr/qr.dart';
import 'package:eventpass/qr/qr_publisher.dart';

import '../support/fake_admin_repository.dart';
import '../support/fake_auth.dart';
import '../support/fake_location.dart';
import '../support/fake_qr_repository.dart';
import '../support/fakes.dart';

Future<void> _pumpApp(WidgetTester tester, FakeAuthRepository authRepo) async {
  final events = FakeEventRepository({});
  final attendance = FakeAttendanceRepository();
  await tester.pumpWidget(EventPassApp(
    auth: AuthService(authRepo, session: authRepo),
    admins: FakeAdminRepository(),
    events: events,
    attendance: attendance,
    checkIn: CheckInService(events: events, attendance: attendance),
    location: FakeLocationProvider(
      const LocationReading.ok(LatLng(8.15, 123.85)),
    ),
    qrPublisherFor: (eventId) => QrPublisher(
      repository: FakeQrTokenRepository(),
      eventId: eventId,
      rotator: QrRotator(random: Random(1)),
    ),
  ));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('toggles between dark and light mode on sign-in screen', (tester) async {
    await _pumpApp(tester, FakeAuthRepository());

    var app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.light);

    await tester.tap(find.byKey(const Key('themeToggleButton')));
    await tester.pumpAndSettle();

    app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);

    await tester.tap(find.byKey(const Key('themeToggleButton')));
    await tester.pumpAndSettle();

    app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.light);
  });

  testWidgets('toggles theme from student home and profile tab', (tester) async {
    await _pumpApp(
      tester,
      FakeAuthRepository(
        restoredUser: const AppUser(uid: 'u1', email: 'student@school.edu'),
      ),
    );

    await tester.tap(find.byKey(const Key('themeToggleButton')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.dark,
    );

    await tester.tap(find.text('Profile').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('profileThemeToggle')));
    await tester.pumpAndSettle();
    expect(
      tester.widget<MaterialApp>(find.byType(MaterialApp)).themeMode,
      ThemeMode.light,
    );
  });
}
