import 'dart:async';

import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';

class FakeEventRepository
    implements EventRepository, EventCancelRepository, EventStreamRepository {
  FakeEventRepository(this._events);
  final Map<String, Event> _events;
  final StreamController<List<Event>> _controller =
      StreamController<List<Event>>.broadcast();
  int _nextId = 1;

  void _emit() {
    if (!_controller.isClosed) {
      _controller.add(_events.values.toList());
    }
  }

  @override
  Stream<List<Event>> watchEvents() => Stream.multi((controller) {
        controller.add(_events.values.toList());
        final sub = _controller.stream.listen(
          controller.add,
          onError: controller.addError,
        );
        controller.onCancel = sub.cancel;
      });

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
      category: event.category,
      dayLabel: event.dayLabel,
      sessionLabel: event.sessionLabel,
    );
    _events[created.id] = created;
    _emit();
    return created;
  }

  @override
  Future<Event> updateEvent(String id, NewEvent event) async {
    final existing = _events[id];
    if (existing == null) throw const EventNotFoundException();
    final updated = Event(
      id: id,
      name: event.name,
      center: event.center,
      radiusMeters: event.radiusMeters,
      startsAt: event.startsAt,
      endsAt: event.endsAt,
      cancelled: existing.cancelled,
      category: event.category,
      dayLabel: event.dayLabel,
      sessionLabel: event.sessionLabel,
    );
    _events[id] = updated;
    _emit();
    return updated;
  }

  @override
  Future<Event> setCancelled(String id, {required bool cancelled}) async {
    final existing = _events[id];
    if (existing == null) throw const EventNotFoundException();
    final updated = Event(
      id: id,
      name: existing.name,
      center: existing.center,
      radiusMeters: existing.radiusMeters,
      startsAt: existing.startsAt,
      endsAt: existing.endsAt,
      cancelled: cancelled,
      category: existing.category,
      dayLabel: existing.dayLabel,
      sessionLabel: existing.sessionLabel,
    );
    _events[id] = updated;
    _emit();
    return updated;
  }
}

class FakeAttendanceRepository
    implements AttendanceRepository, AttendanceStreamRepository {
  FakeAttendanceRepository({this.rejectSave = false});

  final bool rejectSave;
  final List<Attendance> saved = [];
  final StreamController<String> _savedController =
      StreamController<String>.broadcast();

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
    if (!_savedController.isClosed) {
      _savedController.add(attendance.eventId);
    }
  }

  @override
  Future<List<Attendance>> listForEvent(String eventId) async =>
      saved.where((a) => a.eventId == eventId).toList();

  @override
  Future<List<Attendance>> listForStudent(String studentId) async =>
      saved.where((a) => a.studentId == studentId).toList();

  @override
  Stream<List<Attendance>> watchForEvent(String eventId) =>
      Stream.multi((controller) {
        controller.add(saved.where((a) => a.eventId == eventId).toList());
        final sub = _savedController.stream
            .where((id) => id == eventId)
            .listen(
              (_) => controller.add(
                saved.where((a) => a.eventId == eventId).toList(),
              ),
              onError: controller.addError,
            );
        controller.onCancel = sub.cancel;
      });
}
