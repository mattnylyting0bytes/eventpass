import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';
import 'package:eventpass/events/event_repository.dart';

class _Repo implements EventRepository {
  _Repo(this._events);
  final List<Event> _events;

  @override
  Future<Event?> getEvent(String id) async => null;

  @override
  Future<List<Event>> listEvents() async => _events;

  @override
  Future<Event> createEvent(NewEvent event) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<Event> updateEvent(String id, NewEvent event) =>
      throw UnimplementedError('not used in this test');
}

final DateTime _now = DateTime.utc(2026, 11, 20, 10);

Event _event(String id, String name, int startsInHours, int endsInHours) =>
    Event.fromMap(id, {
      'name': name,
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': _now.add(Duration(hours: startsInHours)),
      'endsAt': _now.add(Duration(hours: endsInHours)),
    });

Future<void> _pump(
  WidgetTester tester,
  List<Event> events, {
  void Function(BuildContext, Event)? onSelect,
}) =>
    tester.pumpWidget(MaterialApp(
      home: EventListScreen(
        events: _Repo(events),
        now: () => _now,
        openOnly: false,
        onSelect: onSelect ?? (_, _) {},
      ),
    ));

void main() {
  testWidgets('shows past, open and upcoming events, earliest first', (tester) async {
    await _pump(tester, [
      _event('c', 'Soon', 2, 3),
      _event('a', 'Past', -5, -3),
      _event('b', 'Open', -1, 1),
    ]);
    await tester.pumpAndSettle();
    expect(find.text('All events'), findsOneWidget);
    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title as Text).data)
        .toList();
    expect(titles, ['Past', 'Open', 'Soon']);
  });

  testWidgets('shows a message when there are no events', (tester) async {
    await _pump(tester, <Event>[]);
    await tester.pumpAndSettle();
    expect(find.text('No events yet.'), findsOneWidget);
  });

  testWidgets('tapping an event passes it to onSelect', (tester) async {
    Event? picked;
    await _pump(
      tester,
      [_event('a', 'Past', -5, -3)],
      onSelect: (_, event) => picked = event,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event_a')));
    expect(picked?.id, 'a');
  });
}