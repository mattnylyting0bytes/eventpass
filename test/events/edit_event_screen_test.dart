import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/screens/create_event_screen.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';
import '../support/fakes.dart';

class _FailingUpdateRepo implements EventRepository {
  @override
  Future<Event?> getEvent(String id) async => null;

  @override
  Future<List<Event>> listEvents() async => [];

  @override
  Future<Event> createEvent(NewEvent event) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<Event> updateEvent(String id, NewEvent event) async =>
      throw StateError('boom');
}

final DateTime _now = DateTime(2026, 12, 5, 9);

final Event _event = Event.fromMap('e1', {
  'name': 'Registration',
  'lat': 8.49237,
  'lng': 123.798472,
  'radiusMeters': 200,
  'startsAt': DateTime(2026, 11, 30, 13),
  'endsAt': DateTime(2026, 12, 31, 17),
});

const Key _name = Key('eventName');
const Key _lat = Key('eventLatitude');
const Key _lng = Key('eventLongitude');
const Key _radius = Key('eventRadius');
const Key _pickEnd = Key('pickEndButton');
const Key _save = Key('saveEventButton');

/// What the edit form closed with: true after a save, null if it was just closed.
bool? _result;

Future<void> _open(
  WidgetTester tester,
  EventRepository repo, {
  List<DateTime?>? picks,
}) async {
  _result = null;
  final queue = [...?picks];
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      body: Center(
        child: Builder(
          builder: (context) => FilledButton(
            key: const Key('open'),
            onPressed: () async {
              _result = await Navigator.of(context).push<bool>(
                MaterialPageRoute<bool>(
                  builder: (_) => CreateEventScreen(
                    events: repo,
                    now: () => _now,
                    pickDateTime: (context, initial) async => queue.removeAt(0),
                    editing: _event,
                  ),
                ),
              );
            },
            child: const Text('open'),
          ),
        ),
      ),
    ),
  ));
  await tester.tap(find.byKey(const Key('open')));
  await tester.pumpAndSettle();
}

String? _text(WidgetTester tester, Key key) =>
    tester.widget<TextField>(find.byKey(key)).controller?.text;

Future<void> _tapSave(WidgetTester tester) async {
  await tester.tap(find.byKey(_save));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('opens with the current details of the event', (tester) async {
    await _open(tester, FakeEventRepository({'e1': _event}));
    expect(find.text('Edit event'), findsOneWidget);
    expect(find.text('Create event'), findsNothing);
    expect(_text(tester, _name), 'Registration');
    expect(_text(tester, _lat), '8.49237');
    expect(_text(tester, _lng), '123.798472');
    expect(_text(tester, _radius), '200');
    expect(find.text('Starts: 2026-11-30 13:00'), findsOneWidget);
    expect(find.text('Ends: 2026-12-31 17:00'), findsOneWidget);
  });

  testWidgets('saving changes updates the event, closes the form and says so', (tester) async {
    final repo = FakeEventRepository({'e1': _event});
    await _open(tester, repo);
    await tester.enterText(find.byKey(_name), 'Registration Day');
    await tester.enterText(find.byKey(_radius), '250');
    await _tapSave(tester);

    final stored = await repo.getEvent('e1');
    expect(stored?.name, 'Registration Day');
    expect(stored?.radiusMeters, 250);
    expect(stored?.startsAt, DateTime(2026, 11, 30, 13));
    expect((await repo.listEvents()).length, 1);
    expect(find.byKey(_save), findsNothing);
    expect(find.text('Event updated.'), findsOneWidget);
    expect(_result, isTrue);
  });

  testWidgets('a newly picked end time is saved', (tester) async {
    final repo = FakeEventRepository({'e1': _event});
    await _open(tester, repo, picks: [DateTime(2027, 1, 15, 17)]);
    await tester.tap(find.byKey(_pickEnd));
    await tester.pumpAndSettle();
    expect(find.text('Ends: 2027-01-15 17:00'), findsOneWidget);
    await _tapSave(tester);
    expect((await repo.getEvent('e1'))?.endsAt, DateTime(2027, 1, 15, 17));
  });

  testWidgets('a bad value shows a message and changes nothing', (tester) async {
    final repo = FakeEventRepository({'e1': _event});
    await _open(tester, repo);
    await tester.enterText(find.byKey(_lat), '999');
    await _tapSave(tester);
    expect(find.text('Latitude must be a number from -90 to 90.'), findsOneWidget);
    expect((await repo.getEvent('e1'))?.center.latitude, 8.49237);
    expect(_result, isNull);
  });

  testWidgets('an end before the start shows a message and changes nothing', (tester) async {
    final repo = FakeEventRepository({'e1': _event});
    await _open(tester, repo, picks: [DateTime(2026, 11, 29, 9)]);
    await tester.tap(find.byKey(_pickEnd));
    await tester.pumpAndSettle();
    await _tapSave(tester);
    expect(find.text('The end must be after the start.'), findsOneWidget);
    expect((await repo.getEvent('e1'))?.endsAt, DateTime(2026, 12, 31, 17));
  });

  testWidgets('an event that no longer exists shows a message', (tester) async {
    await _open(tester, FakeEventRepository({}));
    await _tapSave(tester);
    expect(find.text('This event no longer exists.'), findsOneWidget);
    expect(find.byKey(_save), findsOneWidget);
    expect(_result, isNull);
  });

  testWidgets('a save failure shows a message and keeps the form filled in', (tester) async {
    await _open(tester, _FailingUpdateRepo());
    await tester.enterText(find.byKey(_name), 'Registration Day');
    await _tapSave(tester);
    expect(
      find.text('Could not save the event. Please try again.'),
      findsOneWidget,
    );
    expect(_text(tester, _name), 'Registration Day');
    expect(tester.widget<FilledButton>(find.byKey(_save)).onPressed, isNotNull);
  });

  testWidgets('going back without saving closes the form with no result', (tester) async {
    final repo = FakeEventRepository({'e1': _event});
    await _open(tester, repo);
    await tester.enterText(find.byKey(_name), 'Not saved');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(_result, isNull);
    expect(find.byKey(const Key('open')), findsOneWidget);
    expect((await repo.getEvent('e1'))?.name, 'Registration');
  });
}