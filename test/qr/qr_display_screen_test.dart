import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:eventpass/qr/qr.dart';
import 'package:eventpass/qr/screens/qr_display_screen.dart';
import 'package:eventpass/qr/qr_publisher.dart';
import 'package:eventpass/qr/qr_repository.dart';
import '../support/fake_qr_repository.dart';

class _SlowRepository implements QrTokenRepository {
  final Completer<void> gate = Completer<void>();
  int calls = 0;

  @override
  Future<void> publish({required String eventId, required QrWindow window}) {
    calls++;
    return gate.future;
  }
}

QrPublisher _publisher(QrTokenRepository repo) => QrPublisher(
      repository: repo,
      eventId: 'e1',
      rotator: QrRotator(random: Random(1)),
    );

Widget _fakeQr(String data) => Text(data, key: const Key('qrData'));

void main() {
  late FakeQrTokenRepository repo;

  Future<void> pumpScreen(WidgetTester tester, {bool fail = false}) async {
    repo = FakeQrTokenRepository(fail: fail);
    await tester.pumpWidget(MaterialApp(
      home: QrDisplayScreen(
        publisher: _publisher(repo),
        now: () => DateTime.utc(2026, 11, 20, 8),
        qrBuilder: _fakeQr,
      ),
    ));
    await tester.pump();
  }

  String shownPayload(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(const Key('qrData'))).data ?? '';

  testWidgets('shows a QR for the event right away', (tester) async {
    await pumpScreen(tester);
    expect(shownPayload(tester), startsWith('eventpass:1:e1:'));
  });

  testWidgets('the QR carries the token that was published', (tester) async {
    await pumpScreen(tester);
    expect(
      parseQrPayload(shownPayload(tester))?.token,
      repo.published.last.window.current.value,
    );
  });

  testWidgets('rotates to a new code after 10 seconds', (tester) async {
    await pumpScreen(tester);
    final first = shownPayload(tester);
    await tester.pump(const Duration(seconds: 10));
    await tester.pump();
    expect(repo.published.length, 2);
    expect(shownPayload(tester), isNot(first));
  });

  testWidgets('does not rotate before 10 seconds', (tester) async {
    await pumpScreen(tester);
    await tester.pump(const Duration(seconds: 9));
    expect(repo.published.length, 1);
  });

  testWidgets('shows a countdown', (tester) async {
    await pumpScreen(tester);
    expect(find.text('New code in 10 s'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(find.text('New code in 7 s'), findsOneWidget);
  });

  testWidgets('hides the QR and shows an error when saving fails', (tester) async {
    await pumpScreen(tester, fail: true);
    expect(find.byKey(const Key('qrData')), findsNothing);
    expect(find.text('Could not update the code. Retrying...'), findsOneWidget);
  });

  testWidgets('stops rotating when the screen is closed', (tester) async {
    await pumpScreen(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 30));
    expect(repo.published.length, 1);
  });

  testWidgets('does not start a new save while one is still running', (tester) async {
    final slow = _SlowRepository();
    await tester.pumpWidget(MaterialApp(
      home: QrDisplayScreen(
        publisher: _publisher(slow),
        now: () => DateTime.utc(2026, 11, 20, 8),
        qrBuilder: _fakeQr,
      ),
    ));
    await tester.pump(const Duration(seconds: 25));
    expect(slow.calls, 1);
    slow.gate.complete();
    await tester.pump();
  });

  testWidgets('draws a real QR image by default', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: QrDisplayScreen(
        publisher: _publisher(FakeQrTokenRepository()),
        now: () => DateTime.utc(2026, 11, 20, 8),
      ),
    ));
    await tester.pump();
    expect(find.byType(QrImageView), findsOneWidget);
  });
}