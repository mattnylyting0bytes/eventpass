import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/screens/create_event_screen.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';
import 'package:eventpass/core/geofence.dart';

import '../support/fakes.dart';

final DateTime _start = DateTime.utc(2026, 11, 20, 8);
final DateTime _end = DateTime.utc(2026, 11, 20, 17);

Event _event({bool cancelled = false}) => Event(
      id: 'e1',
      name: 'Foundation Day',
      center: const LatLng(8.15, 123.85),
      radiusMeters: 100,
      startsAt: _start,
      endsAt: _end,
      cancelled: cancelled,
    );

void main() {
  testWidgets('EventListScreen shows Cancelled label on cancelled events', (tester) async {
    final repo = FakeEventRepository({'e1': _event(cancelled: true)});
    await tester.pumpWidget(MaterialApp(
      home: EventListScreen(
        events: repo,
        now: () => _start.add(const Duration(hours: 1)),
        openOnly: false,
        onSelect: (_, _) {},
      ),
    ));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('cancelledLabel_e1')), findsOneWidget);
  });

  testWidgets('CreateEventScreen shows Cancel button when editing active event', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeEventRepository({'e1': _event()});
    await tester.pumpWidget(MaterialApp(
      home: CreateEventScreen(
        events: repo,
        canceller: repo,
        editing: _event(),
        now: () => _start,
      ),
    ));
    expect(find.byKey(const Key('cancelEventButton')), findsOneWidget);
    expect(find.byKey(const Key('cancelledBanner')), findsNothing);
  });

  testWidgets('cancelling asks for confirmation and keeps event when dismissed', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeEventRepository({'e1': _event()});
    await tester.pumpWidget(MaterialApp(
      home: CreateEventScreen(
        events: repo,
        canceller: repo,
        editing: _event(),
        now: () => _start,
      ),
    ));

    await tester.tap(find.byKey(const Key('cancelEventButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('keepEventButton')));
    await tester.pumpAndSettle();

    final saved = await repo.getEvent('e1');
    expect(saved?.cancelled, isFalse);
  });

  testWidgets('confirming cancel marks event cancelled', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeEventRepository({'e1': _event()});
    await tester.pumpWidget(MaterialApp(
      home: CreateEventScreen(
        events: repo,
        canceller: repo,
        editing: _event(),
        now: () => _start,
      ),
    ));

    await tester.tap(find.byKey(const Key('cancelEventButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmCancelButton')));
    await tester.pumpAndSettle();

    final saved = await repo.getEvent('e1');
    expect(saved?.cancelled, isTrue);
  });

  testWidgets('editing a cancelled event shows banner and Restore button', (tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final repo = FakeEventRepository({'e1': _event(cancelled: true)});
    await tester.pumpWidget(MaterialApp(
      home: CreateEventScreen(
        events: repo,
        canceller: repo,
        editing: _event(cancelled: true),
        now: () => _start,
      ),
    ));

    expect(find.byKey(const Key('cancelledBanner')), findsOneWidget);
    expect(find.byKey(const Key('restoreEventButton')), findsOneWidget);

    await tester.tap(find.byKey(const Key('restoreEventButton')));
    await tester.pumpAndSettle();

    final saved = await repo.getEvent('e1');
    expect(saved?.cancelled, isFalse);
  });
}
