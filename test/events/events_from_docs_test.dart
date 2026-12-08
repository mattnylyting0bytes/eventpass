import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event_mapping.dart';

void main() {
  final start = DateTime.utc(2026, 11, 20, 8);
  final end = DateTime.utc(2026, 11, 20, 17);

  Map<String, Object?> good(String name) => {
        'name': name,
        'lat': 8.15,
        'lng': 123.85,
        'radiusMeters': 100,
        'startsAt': Timestamp.fromDate(start),
        'endsAt': Timestamp.fromDate(end),
      };

  group('eventsFromFirestoreDocs', () {
    test('no documents gives an empty list', () {
      expect(eventsFromFirestoreDocs({}), isEmpty);
    });

    test('converts valid documents', () {
      final events = eventsFromFirestoreDocs({
        'a': good('Alpha'),
        'b': good('Beta'),
      });
      expect(events.map((e) => e.id), ['a', 'b']);
      expect(events.first.startsAt, start);
    });

    test('skips a document with a missing field and keeps the rest', () {
      final broken = good('Broken')..remove('endsAt');
      final events = eventsFromFirestoreDocs({'a': good('Alpha'), 'x': broken});
      expect(events.map((e) => e.id), ['a']);
    });

    test('skips a document with invalid coordinates and keeps the rest', () {
      final broken = good('Broken')..['lat'] = 999;
      final events = eventsFromFirestoreDocs({'x': broken, 'a': good('Alpha')});
      expect(events.map((e) => e.id), ['a']);
    });

    test('all documents broken gives an empty list', () {
      final broken = good('Broken')..['name'] = '   ';
      expect(eventsFromFirestoreDocs({'x': broken}), isEmpty);
    });
  });
}