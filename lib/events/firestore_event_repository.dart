import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eventpass/core/firestore_ids.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_mapping.dart';
import 'package:eventpass/events/event_repository.dart';

class FirestoreEventRepository
    implements EventRepository, EventCancelRepository, EventStreamRepository {
  const FirestoreEventRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Future<Event?> getEvent(String id) async {
    validateDocId(id, 'id');
    final snap = await _db.collection('events').doc(id).get();
    final data = snap.data();
    if (data == null) return null;
    return eventFromFirestoreData(snap.id, data);
  }

  @override
  Future<List<Event>> listEvents() async {
    final snap = await _db.collection('events').get();
    return eventsFromFirestoreDocs({
      for (final doc in snap.docs) doc.id: doc.data(),
    });
  }

  @override
  Stream<List<Event>> watchEvents() {
    return _db.collection('events').snapshots().map((snap) {
      return eventsFromFirestoreDocs({
        for (final doc in snap.docs) doc.id: doc.data(),
      });
    });
  }

  @override
  Future<Event> createEvent(NewEvent event) async {
    final ref = _db.collection('events').doc();
    await ref.set(newEventToData(event));
    return Event(
      id: ref.id,
      name: event.name,
      center: event.center,
      radiusMeters: event.radiusMeters,
      startsAt: event.startsAt,
      endsAt: event.endsAt,
      category: event.category,
      dayLabel: event.dayLabel,
      sessionLabel: event.sessionLabel,
    );
  }

  @override
  Future<Event> updateEvent(String id, NewEvent event) async {
    validateDocId(id, 'id');
    try {
      await _db.collection('events').doc(id).update(newEventToData(event));
    } on FirebaseException catch (e) {
      if (e.code == 'not-found') throw const EventNotFoundException();
      rethrow;
    }
    final existing = await getEvent(id);
    if (existing == null) throw const EventNotFoundException();
    return existing;
  }

  @override
  Future<Event> setCancelled(String id, {required bool cancelled}) async {
    validateDocId(id, 'id');
    try {
      await _db.collection('events').doc(id).update({'cancelled': cancelled});
    } on FirebaseException catch (e) {
      if (e.code == 'not-found') throw const EventNotFoundException();
      rethrow;
    }
    final updated = await getEvent(id);
    if (updated == null) throw const EventNotFoundException();
    return updated;
  }
}
