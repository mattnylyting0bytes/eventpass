import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/codes/printable_slips_pdf.dart';
import 'package:eventpass/codes/single_use_code.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event.dart';

void main() {
  test('generated codes are 8 characters from the unambiguous alphabet', () {
    final rng = Random(42);
    for (var i = 0; i < 50; i++) {
      final code = generateSingleUseCodeString(rng);
      expect(code.length, 8);
      expect(isValidSingleUseCode(code), isTrue);
      expect(code, isNot(contains('0')));
      expect(code, isNot(contains('O')));
      expect(code, isNot(contains('1')));
      expect(code, isNot(contains('I')));
    }
  });

  test('normalizeSingleUseCode trims and uppercases', () {
    expect(normalizeSingleUseCode(' abcd2345 '), 'ABCD2345');
    expect(isValidSingleUseCode(' abcd2345 '), isTrue);
    expect(isValidSingleUseCode('SHORT'), isFalse);
    expect(isValidSingleUseCode('ABCD01OI'), isFalse);
  });

  test('SingleUseCode.fromMap parses used and unused states', () {
    final now = DateTime.utc(2026, 12, 7, 10);
    final unused = SingleUseCode.fromMap({
      'code': 'ABCD2345',
      'eventId': 'e1',
      'createdAt': now,
    });
    expect(unused.isUsed, isFalse);

    final used = SingleUseCode.fromMap({
      'code': 'ABCD2345',
      'eventId': 'e1',
      'createdAt': now,
      'usedByEmail': 'matt@school.edu',
      'usedAt': now,
    });
    expect(used.isUsed, isTrue);
    expect(used.usedByEmail, 'matt@school.edu');
  });

  test('buildPrintableSlipsPdf generates valid PDF bytes for unused slips', () async {
    final now = DateTime.utc(2026, 12, 7, 10);
    final event = Event(
      id: 'e1',
      name: 'IT DAYS - Day 1 Morning In',
      center: const LatLng(8.4857, 124.6565),
      radiusMeters: 100,
      startsAt: now,
      endsAt: now.add(const Duration(hours: 1)),
      category: 'IT DAYS',
      dayLabel: 'Day 1',
      sessionLabel: 'Morning In',
    );
    final bytes = await buildPrintableSlipsPdf(event, [
      SingleUseCode(code: 'ABCD2345', eventId: 'e1', createdAt: now),
      SingleUseCode(
        code: 'EFGH6789',
        eventId: 'e1',
        createdAt: now,
        usedByEmail: 'used@school.edu',
        usedAt: now,
      ),
    ]);
    expect(bytes.length, greaterThan(500));
    expect(ascii.decode(bytes.take(5).toList()), '%PDF-');
  });
}
