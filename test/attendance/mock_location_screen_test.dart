import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/screens/check_in_screen.dart';
import 'package:eventpass/attendance/check_in_service.dart';
import 'package:eventpass/core/location.dart';
import 'package:eventpass/qr/qr.dart';
import '../support/fake_location.dart';
import '../support/fakes.dart';

void main() {
  testWidgets('a fake location shows a message and saves nothing', (tester) async {
    final attendance = FakeAttendanceRepository();
    await tester.pumpWidget(MaterialApp(
      home: CheckInScreen(
        eventId: 'e1',
        studentId: 's1',
        service: CheckInService(
          events: FakeEventRepository({}),
          attendance: attendance,
        ),
        location: FakeLocationProvider(
          const LocationReading.failed(LocationStatus.mockedLocation),
        ),
        scannerBuilder: (onScanned) => TextButton(
          key: const Key('scan'),
          onPressed: () => onScanned(
            buildQrPayload(eventId: 'e1', token: 'AAAAAAAAAAAAAAAAAAAAAA'),
          ),
          child: const Text('scan'),
        ),
      ),
    ));
    await tester.tap(find.byKey(const Key('scan')));
    await tester.pumpAndSettle();
    expect(
      find.text('A fake location was detected. Turn it off and try again.'),
      findsOneWidget,
    );
    expect(attendance.saved, isEmpty);
  });
}