import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_mapping.dart';
import 'package:eventpass/events/screens/create_event_screen.dart';
import 'package:eventpass/events/screens/event_list_screen.dart';

import '../support/fakes.dart';

final DateTime _now = DateTime.utc(2026, 11, 20, 10);

void main() {
  test('Event.fromMap and newEventToData round-trip category, dayLabel, and sessionLabel', () {
    final newEv = NewEvent.parse(
      name: 'Intrams - Day 1 Morning',
      latitude: '8.15',
      longitude: '123.85',
      radiusMeters: '100',
      startsAt: _now,
      endsAt: _now.add(const Duration(hours: 4)),
      category: 'Intrams',
      dayLabel: 'Day 1',
      sessionLabel: 'Morning',
    );
    final map = newEventToData(newEv);
    expect(map['category'], 'Intrams');
    expect(map['dayLabel'], 'Day 1');
    expect(map['sessionLabel'], 'Morning');

    final parsed = Event.fromMap('e1', {
      'name': 'Intrams - Day 1 Morning',
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': _now,
      'endsAt': _now.add(const Duration(hours: 4)),
      'category': 'Intrams',
      'dayLabel': 'Day 1',
      'sessionLabel': 'Morning',
    });
    expect(parsed.category, 'Intrams');
    expect(parsed.sessionSummary, 'Day 1 · Morning');
  });

  test('groupEventsByCategory groups categorized events and puts uncategorized last', () {
    final e1 = Event(
      id: '1',
      name: 'Other',
      center: const LatLng(8.15, 123.85),
      radiusMeters: 100,
      startsAt: _now,
      endsAt: _now.add(const Duration(hours: 2)),
    );
    final e2 = Event(
      id: '2',
      name: 'Intrams Day 1 AM',
      center: const LatLng(8.15, 123.85),
      radiusMeters: 100,
      startsAt: _now,
      endsAt: _now.add(const Duration(hours: 2)),
      category: 'Intrams',
      dayLabel: 'Day 1',
      sessionLabel: 'Morning',
    );
    final e3 = Event(
      id: '3',
      name: 'Intrams Day 1 PM',
      center: const LatLng(8.15, 123.85),
      radiusMeters: 100,
      startsAt: _now.add(const Duration(hours: 4)),
      endsAt: _now.add(const Duration(hours: 6)),
      category: 'Intrams',
      dayLabel: 'Day 1',
      sessionLabel: 'Afternoon',
    );

    final groups = groupEventsByCategory([e1, e2, e3]);
    expect(groups.length, 2);
    expect(groups[0].category, 'Intrams');
    expect(groups[0].events.map((e) => e.id).toList(), ['2', '3']);
    expect(groups[1].category, isNull);
    expect(groups[1].events.single.id, '1');
  });

  testWidgets('CreateEventScreen by-day schedule creates Dec 1-5 In/Out sessions under IT DAYS', (tester) async {
    tester.view.physicalSize = const Size(800, 1800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final picks = [DateTime(2026, 12, 1), DateTime(2026, 12, 5)];
    final repo = FakeEventRepository({});
    await tester.pumpWidget(MaterialApp(
      home: CreateEventScreen(
        events: repo,
        now: () => _now,
        pickDateTime: (_, _) async => picks.removeAt(0),
      ),
    ));

    await tester.enterText(find.byKey(const Key('eventName')), 'IT DAYS');
    await tester.enterText(find.byKey(const Key('eventCategory')), 'IT DAYS');
    await tester.tap(find.byKey(const Key('multiSessionSwitch')));
    await tester.pumpAndSettle();

    await tester.enterText(find.byKey(const Key('eventLatitude')), '8.15');
    await tester.enterText(find.byKey(const Key('eventLongitude')), '123.85');
    await tester.tap(find.byKey(const Key('pickStartButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pickEndButton')));
    await tester.pumpAndSettle();

    expect(
      find.text('Will create 20 sessions (5 days × 4 slots).'),
      findsOneWidget,
    );

    await tester.tap(find.byKey(const Key('saveEventButton')));
    await tester.pumpAndSettle();

    final created = await repo.listEvents();
    expect(created.length, 20);
    expect(created.every((e) => e.category == 'IT DAYS'), isTrue);
    final day1MorningIn = created.firstWhere(
      (e) => e.dayLabel == 'Day 1' && e.sessionLabel == 'Morning In',
    );
    expect(day1MorningIn.startsAt.toLocal().hour, 7);
    expect(day1MorningIn.startsAt.toLocal().minute, 20);
    expect(day1MorningIn.endsAt.toLocal().hour, 8);
    expect(day1MorningIn.endsAt.toLocal().minute, 0);
  });

  testWidgets('EventListScreen groups events under category headers', (tester) async {
    final repo = FakeEventRepository({
      'e1': Event(
        id: 'e1',
        name: 'Intrams - Day 1 Morning',
        center: const LatLng(8.15, 123.85),
        radiusMeters: 100,
        startsAt: _now,
        endsAt: _now.add(const Duration(hours: 2)),
        category: 'Intrams',
        dayLabel: 'Day 1',
        sessionLabel: 'Morning',
      ),
      'e2': Event(
        id: 'e2',
        name: 'Intrams - Day 1 Afternoon',
        center: const LatLng(8.15, 123.85),
        radiusMeters: 100,
        startsAt: _now.add(const Duration(hours: 4)),
        endsAt: _now.add(const Duration(hours: 6)),
        category: 'Intrams',
        dayLabel: 'Day 1',
        sessionLabel: 'Afternoon',
      ),
    });

    await tester.pumpWidget(MaterialApp(
      home: EventListScreen(
        events: repo,
        now: () => _now,
        openOnly: false,
        onSelect: (_, _) {},
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('categoryHeader_Intrams')), findsOneWidget);
    expect(find.text('Intrams'), findsOneWidget);
    expect(find.text('2 sessions'), findsOneWidget);
    expect(find.text('Intrams - Day 1 Morning'), findsNothing);

    await tester.tap(find.byKey(const Key('categoryHeader_Intrams')));
    await tester.pumpAndSettle();

    expect(find.text('Day 1'), findsOneWidget);
    expect(find.text('Intrams - Day 1 Morning'), findsOneWidget);
    expect(find.text('Intrams - Day 1 Afternoon'), findsOneWidget);

    await tester.tap(find.byKey(const Key('cancelCategory_Intrams')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmCancelAllButton')));
    await tester.pumpAndSettle();

    final afterCancel = await repo.listEvents();
    expect(afterCancel.every((e) => e.cancelled), isTrue);

    await tester.tap(find.byKey(const Key('restoreCategory_Intrams')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('confirmCancelAllButton')));
    await tester.pumpAndSettle();

    final afterRestore = await repo.listEvents();
    expect(afterRestore.every((e) => !e.cancelled), isTrue);
  });

  testWidgets('student mode (excludeCancelled) hides Cancel all in CategorySessionsScreen',
      (tester) async {
    final now = DateTime.utc(2026, 12, 10, 9);
    final repo = FakeEventRepository({
      'e1': Event(
        id: 'e1',
        name: 'Intrams - Day 1 Morning',
        center: const LatLng(8.4857, 124.6565),
        radiusMeters: 100,
        startsAt: now.subtract(const Duration(hours: 1)),
        endsAt: now.add(const Duration(hours: 2)),
        category: 'Intrams',
        dayLabel: 'Day 1',
        sessionLabel: 'Morning',
      ),
    });

    await tester.pumpWidget(MaterialApp(
      home: EventListScreen(
        events: repo,
        now: () => now,
        openOnly: false,
        excludeCancelled: true,
        onSelect: (_, _) {},
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('categoryHeader_Intrams')));
    await tester.pumpAndSettle();

    expect(find.text('Intrams - Day 1 Morning'), findsOneWidget);
    expect(find.byKey(const Key('cancelCategory_Intrams')), findsNothing);
    expect(find.text('Cancel all'), findsNothing);
  });
}
