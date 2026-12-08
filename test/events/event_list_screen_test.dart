import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';
import 'package:eventpass/events/event_repository.dart';

class _Repo implements EventRepository {
  _Repo(this._onList);
  final Future<List<Event>> Function() _onList;

  @override
  Future<Event?> getEvent(String id) async => null;

  @override
  Future<List<Event>> listEvents() => _onList();

  @override
  Future<Event> createEvent(NewEvent event) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<Event> updateEvent(String id, NewEvent event) =>
      throw UnimplementedError('not used in this test');
}

final DateTime _now = DateTime.utc(2026, 11, 20, 10);

Event _event(String id, String name, Duration startsIn, Duration endsIn) =>
    Event.fromMap(id, {
      'name': name,
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': _now.add(startsIn),
      'endsAt': _now.add(endsIn),
    });

Event _openEvent(String id, String name, {int startedHoursAgo = 1}) => _event(
      id,
      name,
      Duration(hours: -startedHoursAgo),
      const Duration(hours: 1),
    );

Future<void> _pump(
  WidgetTester tester,
  Future<List<Event>> Function() onList, {
  void Function(BuildContext, Event)? onSelect,
}) =>
    tester.pumpWidget(MaterialApp(
      home: EventListScreen(
        events: _Repo(onList),
        now: () => _now,
        onSelect: onSelect ?? (_, _) {},
      ),
    ));

void main() {
  testWidgets('shows only events that are open now', (tester) async {
    await _pump(tester, () async => [
          _openEvent('a', 'Alpha'),
          _event('b', 'Beta', const Duration(hours: 2), const Duration(hours: 3)),
          _event('c', 'Gamma', const Duration(hours: -3), const Duration(hours: -1)),
        ]);
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Beta'), findsNothing);
    expect(find.text('Gamma'), findsNothing);
  });

  testWidgets('lists the earliest start first', (tester) async {
    await _pump(tester, () async => [
          _openEvent('b', 'Later', startedHoursAgo: 1),
          _openEvent('a', 'Earlier', startedHoursAgo: 3),
        ]);
    await tester.pumpAndSettle();
    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title as Text).data)
        .toList();
    expect(titles, ['Earlier', 'Later']);
  });

  testWidgets('shows a message when no event is open', (tester) async {
    await _pump(tester, () async => <Event>[]);
    await tester.pumpAndSettle();
    expect(find.text('No events are open right now.'), findsOneWidget);
  });

  testWidgets('tapping an event passes it to onSelect', (tester) async {
    Event? picked;
    await _pump(
      tester,
      () async => [_openEvent('a', 'Alpha')],
      onSelect: (_, event) => picked = event,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('event_a')));
    expect(picked?.id, 'a');
  });

  testWidgets('shows a spinner while loading', (tester) async {
    final completer = Completer<List<Event>>();
    await _pump(tester, () => completer.future);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    completer.complete([_openEvent('a', 'Alpha')]);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Alpha'), findsOneWidget);
  });

  testWidgets('load failure shows a message and Try again recovers', (tester) async {
    var calls = 0;
    await _pump(tester, () async {
      calls++;
      if (calls == 1) throw StateError('boom');
      return [_openEvent('a', 'Alpha')];
    });
    await tester.pumpAndSettle();
    expect(find.text('Could not load events.'), findsOneWidget);
    expect(find.text('Alpha'), findsNothing);
    await tester.tap(find.byKey(const Key('retryButton')));
    await tester.pumpAndSettle();
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Could not load events.'), findsNothing);
  });
}