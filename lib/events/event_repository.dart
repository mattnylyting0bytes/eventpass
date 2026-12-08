import 'package:eventpass/events/event.dart';

/// Thrown when an event that should be changed no longer exists.
class EventNotFoundException implements Exception {
  const EventNotFoundException();
}

abstract interface class EventRepository {
  Future<Event?> getEvent(String id);

  /// All events. The caller decides which ones to show.
  Future<List<Event>> listEvents();

  /// Saves a new event and returns it with its new id.
  Future<Event> createEvent(NewEvent event);

  /// Replaces the details of an existing event and returns it.
  /// Throws [EventNotFoundException] when there is no such event.
  Future<Event> updateEvent(String id, NewEvent event);
}

abstract interface class EventCancelRepository {
  /// Marks an event as cancelled or active and returns the updated event.
  /// Throws [EventNotFoundException] when there is no such event.
  Future<Event> setCancelled(String id, {required bool cancelled});
}

abstract interface class EventStreamRepository {
  /// Live stream of all events.
  Stream<List<Event>> watchEvents();
}
