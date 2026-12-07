import 'package:eventpass/core/geofence.dart';

const int maxEventNameLength = 100;
const double maxEventRadiusMeters = 5000;

class Event {
  const Event({
    required this.id,
    required this.name,
    required this.center,
    required this.radiusMeters,
    required this.startsAt,
    required this.endsAt,
    this.cancelled = false,
    this.category,
    this.dayLabel,
    this.sessionLabel,
  });

  final String id;
  final String name;
  final LatLng center;
  final double radiusMeters;
  final DateTime startsAt;
  final DateTime endsAt;
  final bool cancelled;
  final String? category;
  final String? dayLabel;
  final String? sessionLabel;

  /// Combined day and session label, e.g. `Day 1 · Morning`.
  String? get sessionSummary {
    final parts = [
      if (dayLabel != null && dayLabel!.isNotEmpty) dayLabel!,
      if (sessionLabel != null && sessionLabel!.isNotEmpty) sessionLabel!,
    ];
    return parts.isEmpty ? null : parts.join(' · ');
  }

  factory Event.fromMap(String id, Map<String, Object?> map) {
    final name = _field<String>(map, 'name').trim();
    if (name.isEmpty) {
      throw const FormatException('Field "name" must not be blank');
    }
    final center = LatLng(
      _field<num>(map, 'lat').toDouble(),
      _field<num>(map, 'lng').toDouble(),
    );
    validateLatLng(center, 'center');

    final radius = _field<num>(map, 'radiusMeters').toDouble();
    if (!radius.isFinite || radius <= 0) {
      throw const FormatException('Field "radiusMeters" must be > 0');
    }

    final startsAt = _field<DateTime>(map, 'startsAt');
    final endsAt = _field<DateTime>(map, 'endsAt');
    if (endsAt.isBefore(startsAt)) {
      throw const FormatException('"endsAt" must not be before "startsAt"');
    }

    final rawCancelled = map['cancelled'];
    if (rawCancelled != null && rawCancelled is! bool) {
      throw FormatException(
        'Field "cancelled" must be bool, got ${rawCancelled.runtimeType}',
      );
    }

    return Event(
      id: id,
      name: name,
      center: center,
      radiusMeters: radius,
      startsAt: startsAt,
      endsAt: endsAt,
      cancelled: (rawCancelled as bool?) ?? false,
      category: _optionalText(map, 'category'),
      dayLabel: _optionalText(map, 'dayLabel'),
      sessionLabel: _optionalText(map, 'sessionLabel'),
    );
  }

  bool isActiveAt(DateTime now) =>
      !now.isBefore(startsAt) && !now.isAfter(endsAt);
}

/// An event that does not exist yet. It can only be made with
/// [NewEvent.parse], so an invalid one cannot exist.
class NewEvent {
  const NewEvent._({
    required this.name,
    required this.center,
    required this.radiusMeters,
    required this.startsAt,
    required this.endsAt,
    this.category,
    this.dayLabel,
    this.sessionLabel,
  });

  final String name;
  final LatLng center;
  final double radiusMeters;
  final DateTime startsAt;
  final DateTime endsAt;
  final String? category;
  final String? dayLabel;
  final String? sessionLabel;

  /// Checks the text from the form. Throws a [FormatException] whose message
  /// is fit to show to the admin.
  factory NewEvent.parse({
    required String name,
    required String latitude,
    required String longitude,
    required String radiusMeters,
    required DateTime? startsAt,
    required DateTime? endsAt,
    String? category,
    String? dayLabel,
    String? sessionLabel,
  }) {
    final cleanName = name.trim();
    if (cleanName.isEmpty) {
      throw const FormatException('Enter the event name.');
    }
    if (cleanName.length > maxEventNameLength) {
      throw const FormatException(
        'The name must be at most $maxEventNameLength characters.',
      );
    }

    final lat = _finiteNumber(latitude);
    if (lat == null || lat < -90 || lat > 90) {
      throw const FormatException('Latitude must be a number from -90 to 90.');
    }
    final lng = _finiteNumber(longitude);
    if (lng == null || lng < -180 || lng > 180) {
      throw const FormatException('Longitude must be a number from -180 to 180.');
    }

    final radius = _finiteNumber(radiusMeters);
    if (radius == null || radius <= 0 || radius > maxEventRadiusMeters) {
      throw const FormatException(
        'Radius must be more than 0 and at most 5000 meters.',
      );
    }

    if (startsAt == null) {
      throw const FormatException('Choose a start date and time.');
    }
    if (endsAt == null) {
      throw const FormatException('Choose an end date and time.');
    }
    if (!endsAt.isAfter(startsAt)) {
      throw const FormatException('The end must be after the start.');
    }

    return NewEvent._(
      name: cleanName,
      center: LatLng(lat, lng),
      radiusMeters: radius,
      startsAt: startsAt,
      endsAt: endsAt,
      category: _cleanOptional(category),
      dayLabel: _cleanOptional(dayLabel),
      sessionLabel: _cleanOptional(sessionLabel),
    );
  }
}

/// Events sorted by start time, earliest first (ties broken by id).
/// Returns a new list and does not change [events].
List<Event> sortedByStart(Iterable<Event> events) {
  final sorted = events.toList();
  sorted.sort((a, b) {
    final byStart = a.startsAt.compareTo(b.startsAt);
    return byStart != 0 ? byStart : a.id.compareTo(b.id);
  });
  return sorted;
}

/// Events that are open at [now] and not cancelled, earliest start first (ties broken by id).
/// Returns a new list and does not change [events].
List<Event> openEvents(Iterable<Event> events, DateTime now) =>
    sortedByStart(events.where((e) => !e.cancelled && e.isActiveAt(now)));

class EventCategoryGroup {
  const EventCategoryGroup({required this.category, required this.events});
  final String? category;
  final List<Event> events;
}

/// Groups [events] by [Event.category] in order of first appearance, placing
/// uncategorized events last.
List<EventCategoryGroup> groupEventsByCategory(Iterable<Event> events) {
  final grouped = <String?, List<Event>>{};
  for (final e in events) {
    grouped.putIfAbsent(e.category, () => []).add(e);
  }
  final result = <EventCategoryGroup>[];
  for (final entry in grouped.entries) {
    if (entry.key != null) {
      result.add(EventCategoryGroup(category: entry.key, events: entry.value));
    }
  }
  if (grouped.containsKey(null)) {
    result.add(EventCategoryGroup(category: null, events: grouped[null]!));
  }
  return result;
}

class EventDayGroup {
  const EventDayGroup({required this.dayLabel, required this.events});
  final String? dayLabel;
  final List<Event> events;
}

/// Groups [events] by [Event.dayLabel] in order of first appearance.
List<EventDayGroup> groupEventsByDay(Iterable<Event> events) {
  final grouped = <String?, List<Event>>{};
  for (final e in events) {
    grouped.putIfAbsent(e.dayLabel, () => []).add(e);
  }
  return [
    for (final entry in grouped.entries)
      EventDayGroup(dayLabel: entry.key, events: entry.value),
  ];
}

String? _cleanOptional(String? raw) {
  final trimmed = raw?.trim();
  return (trimmed == null || trimmed.isEmpty) ? null : trimmed;
}

String? _optionalText(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value == null) return null;
  if (value is! String) {
    throw FormatException('Field "$key" must be String, got ${value.runtimeType}');
  }
  final trimmed = value.trim();
  return trimmed.isEmpty ? null : trimmed;
}

double? _finiteNumber(String text) {
  final value = double.tryParse(text.trim());
  return value != null && value.isFinite ? value : null;
}

T _field<T>(Map<String, Object?> map, String key) {
  final value = map[key];
  if (value is! T) {
    throw FormatException('Field "$key" must be $T, got ${value.runtimeType}');
  }
  return value;
}