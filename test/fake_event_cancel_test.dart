import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';
import 'support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 12, 1, 8);
final DateTime _end = DateTime.utc(2026, 12, 1, 17);

Event _event(String id) => Event.fromMap(id, {
      'name': 'Event $id',
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': _start,
      'endsAt': _end,
    });

void main() {
  test('cancelling marks the event and restoring clears it', () async {
    final repo = FakeEventRepository({'e1': _event('e1')});
    await repo.setCancelled('e1', cancelled: true);
    expect((await repo.getEvent('e1'))?.cancelled, isTrue);
    await repo.setCancelled('e1', cancelled: false);
    expect((await repo.getEvent('e1'))?.cancelled, isFalse);
  });

  test('cancelling one event leaves the others alone', () async {
    final repo = FakeEventRepository({
      'e1': _event('e1'),
      'e2': _event('e2'),
    });
    await repo.setCancelled('e1', cancelled: true);
    expect((await repo.getEvent('e2'))?.cancelled, isFalse);
    expect((await repo.listEvents()).length, 2);
  });

  test('cancelling an event that does not exist throws EventNotFoundException', () {
    final repo = FakeEventRepository({'e1': _event('e1')});
    expect(
      repo.setCancelled('missing', cancelled: true),
      throwsA(isA<EventNotFoundException>()),
    );
  });

  test('editing an event keeps it cancelled', () async {
    final repo = FakeEventRepository({'e1': _event('e1')});
    await repo.setCancelled('e1', cancelled: true);
    final edited = NewEvent.parse(
      name: 'Renamed',
      latitude: '8.2',
      longitude: '123.9',
      radiusMeters: '250',
      startsAt: _start,
      endsAt: _end,
    );
    final updated = await repo.updateEvent('e1', edited);
    expect(updated.cancelled, isTrue);
    expect((await repo.getEvent('e1'))?.name, 'Renamed');
    expect((await repo.getEvent('e1'))?.cancelled, isTrue);
  });
}