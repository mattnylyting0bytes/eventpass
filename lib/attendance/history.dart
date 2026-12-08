import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/events/event.dart';

const String unknownEventName = 'Unknown event';

/// One line of a student's history: which event and when they checked in.
class HistoryEntry {
  const HistoryEntry({
    required this.eventId,
    required this.eventName,
    required this.checkedInAt,
  });

  final String eventId;
  final String eventName;
  final DateTime checkedInAt;
}

/// Joins check-ins with their events, newest first (ties broken by event id).
/// A check-in whose event no longer exists is labelled [unknownEventName].
List<HistoryEntry> buildHistory({
  required Iterable<Attendance> attendance,
  required Iterable<Event> events,
}) {
  final namesById = {for (final event in events) event.id: event.name};
  final entries = [
    for (final record in attendance)
      HistoryEntry(
        eventId: record.eventId,
        eventName: namesById[record.eventId] ?? unknownEventName,
        checkedInAt: record.checkedInAt,
      ),
  ];
  entries.sort((a, b) {
    final byTime = b.checkedInAt.compareTo(a.checkedInAt);
    return byTime != 0 ? byTime : a.eventId.compareTo(b.eventId);
  });
  return entries;
}