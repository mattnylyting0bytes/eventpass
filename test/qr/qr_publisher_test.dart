import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/qr/qr_repository.dart';
import 'package:eventpass/qr/qr.dart';
import 'package:eventpass/qr/qr_publisher.dart';
import '../support/fake_qr_repository.dart';

void main() {
  final t0 = DateTime.utc(2026, 11, 20, 8);
  const token1 = 'AAAAAAAAAAAAAAAAAAAAAA';
  const token2 = 'BBBBBBBBBBBBBBBBBBBBBB';

  group('qrWindowToData', () {
    test('includes current and previous', () {
      final w = QrWindow(
        current: QrToken(value: token2, issuedAt: t0),
        previous: QrToken(value: token1, issuedAt: t0),
      );
      expect(qrWindowToData(w), {'current': token2, 'previous': token1});
    });
    test('omits previous when there is none', () {
      final w = QrWindow(current: QrToken(value: token1, issuedAt: t0));
      expect(qrWindowToData(w), {'current': token1});
    });
  });

  group('QrPublisher', () {
    late FakeQrTokenRepository repo;
    late QrPublisher publisher;

    setUp(() {
      repo = FakeQrTokenRepository();
      publisher = QrPublisher(
        repository: repo,
        eventId: 'e1',
        rotator: QrRotator(random: Random(1)),
      );
    });

    test('publishes the new window under the event id', () async {
      await publisher.rotateAndPublish(t0);
      expect(repo.published.length, 1);
      expect(repo.published.first.eventId, 'e1');
      expect(repo.published.first.window.previous, isNull);
    });

    test('returns the window it published', () async {
      final w = await publisher.rotateAndPublish(t0);
      expect(identical(w, repo.published.first.window), isTrue);
    });

    test('second rotation publishes the old token as previous', () async {
      await publisher.rotateAndPublish(t0);
      await publisher.rotateAndPublish(t0.add(const Duration(seconds: 10)));
      final first = repo.published[0].window;
      final second = repo.published[1].window;
      expect(second.previous?.value, first.current.value);
    });

    test('repository failure is not swallowed', () {
      final failing = QrPublisher(
        repository: FakeQrTokenRepository(fail: true),
        eventId: 'e1',
        rotator: QrRotator(random: Random(1)),
      );
      expect(() => failing.rotateAndPublish(t0), throwsStateError);
    });

    test('blank eventId throws ArgumentError', () {
      expect(
        () => QrPublisher(
          repository: repo,
          eventId: ' ',
          rotator: QrRotator(random: Random(1)),
        ),
        throwsArgumentError,
      );
    });
  });
}