import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/screens/create_event_screen.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';
import '../support/fakes.dart';

class _FailingRepo implements EventRepository {
  @override
  Future<Event?> getEvent(String id) async => null;

  @override
  Future<List<Event>> listEvents() async => [];

  @override
  Future<Event> createEvent(NewEvent event) async => throw StateError('boom');

  @override
  Future<Event> updateEvent(String id, NewEvent event) =>
      throw UnimplementedError('not used in this test');
}

class _SlowRepo implements EventRepository {
  final Completer<Event> gate = Completer<Event>();
  int calls = 0;

  @override
  Future<Event?> getEvent(String id) async => null;

  @override
  Future<List<Event>> listEvents() async => [];

  @override
  Future<Event> createEvent(NewEvent event) {
    calls++;
    return gate.future;
  }

  @override
  Future<Event> updateEvent(String id, NewEvent event) =>
      throw UnimplementedError('not used in this test');
}

final DateTime _now = DateTime(2026, 11, 28, 9);
final DateTime _start = DateTime(2026, 12, 1, 8);
final DateTime _end = DateTime(2026, 12, 1, 17);

const Key _name = Key('eventName');
const Key _lat = Key('eventLatitude');
const Key _lng = Key('eventLongitude');
const Key _radius = Key('eventRadius');
const Key _pickStart = Key('pickStartButton');
const Key _pickEnd = Key('pickEndButton');
const Key _save = Key('saveEventButton');

Future<void> _open(
  WidgetTester tester,
  EventRepository repo,
  List<DateTime?> picks,
) async {
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Center(
        child: Builder(
          builder: (context) => FilledButton(
            key: const Key('open'),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => CreateEventScreen(
                  events: repo,
                  now: () => _now,
                  pickDateTime: (context, initial) async => picks.removeAt(0),
                ),
              ),
            ),
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
}

Future<void> _fill(
  WidgetTester tester, {
  String name = 'Foundation Day',
  String lat = '8.15',
  String lng = '123.85',
  String? radius,
}) async {
  await tester.enterText(find.byKey(_name), name);
  await tester.enterText(find.byKey(_lat), lat);
  await tester.enterText(find.byKey(_lng), lng);
  if (radius != null) await tester.enterText(find.byKey(_radius), radius);
}

Future<void> _pickBoth(WidgetTester tester) async {
  await tester.tap(find.byKey(_pickStart));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(_pickEnd));
  await tester.pumpAndSettle();
}

Future<void> _tapSave(WidgetTester tester) async {
  await tester.tap(find.byKey(_save));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('shows the fields, the time buttons and Save', (tester) async {
    await _open(tester, FakeEventRepository({}), []);
    expect(find.byKey(_name), findsOneWidget);
    expect(find.byKey(_lat), findsOneWidget);
    expect(find.byKey(_lng), findsOneWidget);
    expect(find.byKey(_radius), findsOneWidget);
    expect(find.text('Choose start'), findsOneWidget);
    expect(find.text('Choose end'), findsOneWidget);
    expect(find.byKey(_save), findsOneWidget);
    expect(
      tester.widget<TextField>(find.byKey(_radius)).controller?.text,
      '100',
    );
  });

  testWidgets('valid input saves the event, closes the form and says so', (tester) async {
    final repo = FakeEventRepository({});
    await _open(tester, repo, [_start, _end]);
    await _fill(tester, radius: '150');
    await _pickBoth(tester);
    await _tapSave(tester);

    final saved = await repo.listEvents();
    expect(saved.length, 1);
    expect(saved.first.name, 'Foundation Day');
    expect(saved.first.radiusMeters, 150);
    expect(saved.first.startsAt, _start);
    expect(saved.first.endsAt, _end);
    expect(find.byKey(_save), findsNothing);
    expect(find.text('Event created.'), findsOneWidget);
  });

  testWidgets('a blank name shows a message and saves nothing', (tester) async {
    final repo = FakeEventRepository({});
    await _open(tester, repo, [_start, _end]);
    await _fill(tester, name: '   ');
    await _pickBoth(tester);
    await _tapSave(tester);
    expect(find.text('Enter the event name.'), findsOneWidget);
    expect(await repo.listEvents(), isEmpty);
  });

  testWidgets('a bad latitude shows a message and saves nothing', (tester) async {
    final repo = FakeEventRepository({});
    await _open(tester, repo, [_start, _end]);
    await _fill(tester, lat: '95');
    await _pickBoth(tester);
    await _tapSave(tester);
    expect(find.text('Latitude must be a number from -90 to 90.'), findsOneWidget);
    expect(await repo.listEvents(), isEmpty);
  });

  testWidgets('no start chosen shows a message and saves nothing', (tester) async {
    final repo = FakeEventRepository({});
    await _open(tester, repo, []);
    await _fill(tester);
    await _tapSave(tester);
    expect(find.text('Choose a start date and time.'), findsOneWidget);
    expect(await repo.listEvents(), isEmpty);
  });

  testWidgets('cancelling the picker leaves the time unset', (tester) async {
    final repo = FakeEventRepository({});
    await _open(tester, repo, [null]);
    await _fill(tester);
    await tester.tap(find.byKey(_pickStart));
    await tester.pumpAndSettle();
    expect(find.text('Choose start'), findsOneWidget);
    await _tapSave(tester);
    expect(find.text('Choose a start date and time.'), findsOneWidget);
    expect(await repo.listEvents(), isEmpty);
  });

  testWidgets('an end before the start shows a message and saves nothing', (tester) async {
    final repo = FakeEventRepository({});
    await _open(tester, repo, [_end, _start]);
    await _fill(tester);
    await _pickBoth(tester);
    await _tapSave(tester);
    expect(find.text('The end must be after the start.'), findsOneWidget);
    expect(await repo.listEvents(), isEmpty);
  });

  testWidgets('a save failure shows a message and keeps the form filled in', (tester) async {
    await _open(tester, _FailingRepo(), [_start, _end]);
    await _fill(tester);
    await _pickBoth(tester);
    await _tapSave(tester);
    expect(
      find.text('Could not save the event. Please try again.'),
      findsOneWidget,
    );
    expect(
      tester.widget<TextField>(find.byKey(_name)).controller?.text,
      'Foundation Day',
    );
    expect(tester.widget<FilledButton>(find.byKey(_save)).onPressed, isNotNull);
  });

  testWidgets('tapping Save twice while saving saves once', (tester) async {
    final repo = _SlowRepo();
    await _open(tester, repo, [_start, _end]);
    await _fill(tester);
    await _pickBoth(tester);
    await tester.tap(find.byKey(_save));
    await tester.pump();
    await tester.tap(find.byKey(_save), warnIfMissed: false);
    await tester.pump();
    expect(repo.calls, 1);
    expect(find.text('Saving...'), findsOneWidget);
    repo.gate.complete(Event.fromMap('x', {
      'name': 'Foundation Day',
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': _start,
      'endsAt': _end,
    }));
    await tester.pumpAndSettle();
    expect(repo.calls, 1);
  });

  testWidgets('a chosen time is shown on its button', (tester) async {
    await _open(tester, FakeEventRepository({}), [_start, _end]);
    await _pickBoth(tester);
    expect(find.text('Starts: 2026-12-01 08:00'), findsOneWidget);
    expect(find.text('Ends: 2026-12-01 17:00'), findsOneWidget);
  });
}