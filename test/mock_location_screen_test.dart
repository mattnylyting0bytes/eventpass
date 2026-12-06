import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/check_in_screen.dart';
import 'package:eventpass/check_in_service.dart';
import 'package:eventpass/location.dart';
import 'package:eventpass/qr.dart';
import 'fake_location.dart';
import 'fakes.dart';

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