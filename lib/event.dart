import 'geofence.dart';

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
  });

  final String id;
  final String name;
  final LatLng center;
  final double radiusMeters;
  final DateTime startsAt;
  final DateTime endsAt;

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

    return Event(
      id: id,
      name: name,
      center: center,
      radiusMeters: radius,
      startsAt: startsAt,
      endsAt: endsAt,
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
  });

  final String name;
  final LatLng center;
  final double radiusMeters;
  final DateTime startsAt;
  final DateTime endsAt;

  /// Checks the text from the form. Throws a [FormatException] whose message
  /// is fit to show to the admin.
  factory NewEvent.parse({
    required String name,
    required String latitude,
    required String longitude,
    required String radiusMeters,
    required DateTime? startsAt,
    required DateTime? endsAt,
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

/// Events that are open at [now], earliest start first (ties broken by id).
/// Returns a new list and does not change [events].
List<Event> openEvents(Iterable<Event> events, DateTime now) =>
    sortedByStart(events.where((e) => e.isActiveAt(now)));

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