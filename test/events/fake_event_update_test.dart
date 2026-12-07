import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';
import '../support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 12, 1, 8);
final DateTime _end = DateTime.utc(2026, 12, 1, 17);

Event _event(String id, String name) => Event.fromMap(id, {
      'name': name,
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': _start,
      'endsAt': _end,
    });

NewEvent _edit() => NewEvent.parse(
      name: 'Renamed',
      latitude: '8.2',
      longitude: '123.9',
      radiusMeters: '250',
      startsAt: _start,
      endsAt: _end.add(const Duration(hours: 2)),
    );

void main() {
  test('updating an event replaces its details and keeps its id', () async {
    final repo = FakeEventRepository({'e1': _event('e1', 'Original')});
    final updated = await repo.updateEvent('e1', _edit());
    expect(updated.id, 'e1');
    expect(updated.name, 'Renamed');
    expect(updated.radiusMeters, 250);
    expect(updated.endsAt, _end.add(const Duration(hours: 2)));

    final stored = await repo.getEvent('e1');
    expect(stored?.name, 'Renamed');
    expect(stored?.center.latitude, 8.2);
  });

  test('updating one event leaves the others alone', () async {
    final repo = FakeEventRepository({
      'e1': _event('e1', 'First'),
      'e2': _event('e2', 'Second'),
    });
    await repo.updateEvent('e1', _edit());
    expect((await repo.getEvent('e2'))?.name, 'Second');
    expect((await repo.listEvents()).length, 2);
  });

  test('updating an event that does not exist throws EventNotFoundException', () {
    final repo = FakeEventRepository({'e1': _event('e1', 'First')});
    expect(
      repo.updateEvent('missing', _edit()),
      throwsA(isA<EventNotFoundException>()),
    );
  });
}