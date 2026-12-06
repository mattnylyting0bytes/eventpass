import 'package:eventpass/attendance.dart';
import 'package:eventpass/event.dart';
import 'package:eventpass/repositories.dart';

class FakeEventRepository implements EventRepository {
  FakeEventRepository(this._events);
  final Map<String, Event> _events;
  int _nextId = 1;

  @override
  Future<Event?> getEvent(String id) async => _events[id];

  @override
  Future<List<Event>> listEvents() async => _events.values.toList();

  @override
  Future<Event> createEvent(NewEvent event) async {
    final created = Event(
      id: 'new${_nextId++}',
      name: event.name,
      center: event.center,
      radiusMeters: event.radiusMeters,
      startsAt: event.startsAt,
      endsAt: event.endsAt,
    );
    _events[created.id] = created;
    return created;
  }

  @override
  Future<Event> updateEvent(String id, NewEvent event) async {
    if (!_events.containsKey(id)) throw const EventNotFoundException();
    final updated = Event(
      id: id,
      name: event.name,
      center: event.center,
      radiusMeters: event.radiusMeters,
      startsAt: event.startsAt,
      endsAt: event.endsAt,
    );
    _events[id] = updated;
    return updated;
  }
}

class FakeAttendanceRepository implements AttendanceRepository {
  FakeAttendanceRepository({this.rejectSave = false});

  final bool rejectSave;
  final List<Attendance> saved = [];

  @override
  Future<bool> hasCheckedIn({
    required String eventId,
    required String studentId,
  }) async =>
      saved.any((a) => a.eventId == eventId && a.studentId == studentId);

  @override
  Future<void> save(Attendance attendance) async {
    if (rejectSave) throw const AttendanceRejectedException();
    saved.add(attendance);
  }

  @override
  Future<List<Attendance>> listForEvent(String eventId) async =>
      saved.where((a) => a.eventId == eventId).toList();

  @override
  Future<List<Attendance>> listForStudent(String studentId) async =>
      saved.where((a) => a.studentId == studentId).toList();
}