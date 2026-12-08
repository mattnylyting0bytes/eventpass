import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/qr/qr.dart';

void main() {
  const goodToken = 'AAAAAAAAAAAAAAAAAAAAAA'; // 22 characters
  final t0 = DateTime.utc(2026, 11, 20, 8, 0, 0);

  group('generateQrToken', () {
    test('is 22 URL-safe characters', () {
      expect(generateQrToken(), matches(RegExp(r'^[A-Za-z0-9_-]{22}$')));
    });
    test('two secure tokens differ', () {
      expect(generateQrToken(), isNot(generateQrToken()));
    });
    test('same seed gives the same token', () {
      expect(generateQrToken(Random(7)), generateQrToken(Random(7)));
    });
  });

  group('QR payload', () {
    test('build then parse round-trips', () {
      final raw = buildQrPayload(eventId: 'e1', token: goodToken);
      expect(raw, 'eventpass:1:e1:$goodToken');
      final parsed = parseQrPayload(raw);
      expect(parsed?.eventId, 'e1');
      expect(parsed?.token, goodToken);
    });

    for (final raw in <String>[
      '',
      'hello',
      'eventpass:2:e1:$goodToken',
      'eventpass:1:e1',
      'eventpass:1:e1:$goodToken:extra',
      'eventpass:1::$goodToken',
      'eventpass:1:e1:short',
      'eventpass:1:a/b:$goodToken',
    ]) {
      test('parse rejects "$raw"', () {
        expect(parseQrPayload(raw), isNull);
      });
    }

    test('build rejects a blank eventId', () {
      expect(() => buildQrPayload(eventId: '  ', token: goodToken), throwsArgumentError);
    });
    test('build rejects an eventId with ":"', () {
      expect(() => buildQrPayload(eventId: 'a:b', token: goodToken), throwsArgumentError);
    });
    test('build rejects an eventId with "/"', () {
      expect(() => buildQrPayload(eventId: 'a/b', token: goodToken), throwsArgumentError);
    });
    test('build rejects a malformed token', () {
      expect(() => buildQrPayload(eventId: 'e1', token: 'short'), throwsArgumentError);
    });
  });

  group('QrRotator', () {
    test('first rotation has a current token and no previous', () {
      final w = QrRotator(random: Random(1)).rotate(t0);
      expect(w.previous, isNull);
      expect(w.current.issuedAt, t0);
    });
    test('second rotation keeps the old token as previous', () {
      final r = QrRotator(random: Random(1));
      final w1 = r.rotate(t0);
      final w2 = r.rotate(t0.add(const Duration(seconds: 10)));
      expect(w2.previous?.value, w1.current.value);
      expect(w2.current.value, isNot(w1.current.value));
    });
    test('third rotation drops the oldest token', () {
      final r = QrRotator(random: Random(1));
      final w1 = r.rotate(t0);
      final w2 = r.rotate(t0.add(const Duration(seconds: 10)));
      final w3 = r.rotate(t0.add(const Duration(seconds: 20)));
      expect(w3.previous?.value, w2.current.value);
      expect(w3.previous?.value, isNot(w1.current.value));
    });
    test('stamps each token with the time it was issued', () {
      final r = QrRotator(random: Random(1));
      r.rotate(t0);
      final later = t0.add(const Duration(seconds: 10));
      expect(r.rotate(later).current.issuedAt, later);
    });
  });
}