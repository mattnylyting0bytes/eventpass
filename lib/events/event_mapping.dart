import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:eventpass/events/event.dart';

Object? _convert(Object? value) =>
    value is Timestamp ? value.toDate().toUtc() : value;

Event eventFromFirestoreData(String id, Map<String, Object?> data) {
  return Event.fromMap(id, {
    for (final entry in data.entries) entry.key: _convert(entry.value),
  });
}

/// The fields saved for a new event. Same shape that [eventFromFirestoreData] reads.
Map<String, Object?> newEventToData(NewEvent event) => {
      'name': event.name,
      'lat': event.center.latitude,
      'lng': event.center.longitude,
      'radiusMeters': event.radiusMeters,
      'startsAt': Timestamp.fromDate(event.startsAt),
      'endsAt': Timestamp.fromDate(event.endsAt),
      if (event.category != null) 'category': event.category,
      if (event.dayLabel != null) 'dayLabel': event.dayLabel,
      if (event.sessionLabel != null) 'sessionLabel': event.sessionLabel,
    };

/// Builds events from raw documents (id -> data). A broken document is
/// skipped and logged, so one bad event cannot hide the others.
List<Event> eventsFromFirestoreDocs(Map<String, Map<String, Object?>> docs) {
  final events = <Event>[];
  for (final entry in docs.entries) {
    try {
      events.add(eventFromFirestoreData(entry.key, entry.value));
    } on FormatException catch (e) {
      debugPrint('Skipped event "${entry.key}": ${e.message}');
    } on ArgumentError catch (e) {
      debugPrint('Skipped event "${entry.key}": ${e.message}');
    }
  }
  return events;
}
