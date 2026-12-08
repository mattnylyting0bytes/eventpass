import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/core/firestore_ids.dart';
import 'package:eventpass/events/event_mapping.dart';

void main() {
  final start = DateTime.utc(2026, 11, 20, 8);
  final end = DateTime.utc(2026, 11, 20, 17);

  Map<String, Object?> data() => {
        'name': 'Foundation Day',
        'lat': 8.15,
        'lng': 123.85,
        'radiusMeters': 100,
        'startsAt': Timestamp.fromDate(start),
        'endsAt': Timestamp.fromDate(end),
      };

  group('eventFromFirestoreData', () {
    test('converts Timestamps to DateTime', () {
      final e = eventFromFirestoreData('e1', data());
      expect(e.startsAt, start);
      expect(e.endsAt, end);
      expect(e.name, 'Foundation Day');
    });
    test('missing startsAt throws FormatException', () {
      final d = data()..remove('startsAt');
      expect(() => eventFromFirestoreData('e1', d), throwsFormatException);
    });
  });

  group('attendanceDocId', () {
    test('joins event and student IDs', () {
      expect(attendanceDocId(eventId: 'e1', studentId: 's1'), 'e1_s1');
    });
    test('ID containing a slash throws ArgumentError', () {
      expect(() => attendanceDocId(eventId: 'e1', studentId: 'a/b'), throwsArgumentError);
    });
    test('blank ID throws ArgumentError', () {
      expect(() => attendanceDocId(eventId: ' ', studentId: 's1'), throwsArgumentError);
    });
  });
}