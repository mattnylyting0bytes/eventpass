import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_mapping.dart';

final DateTime _start = DateTime.utc(2026, 12, 1, 8);
final DateTime _end = DateTime.utc(2026, 12, 1, 17);

NewEvent _newEvent() => NewEvent.parse(
      name: 'Foundation Day',
      latitude: '8.15',
      longitude: '123.85',
      radiusMeters: '100',
      startsAt: _start,
      endsAt: _end,
    );

void main() {
  test('newEventToData has exactly the event fields, with timestamps', () {
    final data = newEventToData(_newEvent());
    expect(data.keys.toSet(), {'name', 'lat', 'lng', 'radiusMeters', 'startsAt', 'endsAt'});
    expect(data['startsAt'], Timestamp.fromDate(_start));
    expect(data['endsAt'], Timestamp.fromDate(_end));
  });

  test('saved data reads back as the same event', () {
    final event = eventFromFirestoreData('x', newEventToData(_newEvent()));
    expect(event.id, 'x');
    expect(event.name, 'Foundation Day');
    expect(event.center.latitude, 8.15);
    expect(event.center.longitude, 123.85);
    expect(event.radiusMeters, 100);
    expect(event.startsAt, _start);
    expect(event.endsAt, _end);
  });
}