import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/events/screens/create_event_screen.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/core/location.dart';
import '../support/fake_location.dart';
import '../support/fakes.dart';

class _GatedLocation implements LocationProvider {
  final Completer<LocationReading> gate = Completer<LocationReading>();
  int calls = 0;

  @override
  Future<LocationReading> currentPosition() {
    calls++;
    return gate.future;
  }
}

final DateTime _now = DateTime(2026, 12, 6, 9);
final DateTime _start = DateTime(2026, 12, 8, 8);
final DateTime _end = DateTime(2026, 12, 8, 17);

const Key _name = Key('eventName');
const Key _lat = Key('eventLatitude');
const Key _lng = Key('eventLongitude');
const Key _useLocation = Key('useLocationButton');
const Key _save = Key('saveEventButton');

Future<void> _open(
  WidgetTester tester, {
  LocationProvider? location,
  FakeEventRepository? repo,
  List<DateTime?>? picks,
}) async {
  final queue = [...?picks];
  tester.view.physicalSize = const Size(800, 1400);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: CreateEventScreen(
      events: repo ?? FakeEventRepository({}),
      now: () => _now,
      pickDateTime: (context, initial) async => queue.removeAt(0),
      location: location,
    ),
  ));
}

String? _text(WidgetTester tester, Key key) =>
    tester.widget<TextField>(find.byKey(key)).controller?.text;

FakeLocationProvider _fake(LocationReading reading) =>
    FakeLocationProvider(reading);

const LocationReading _here = LocationReading.ok(LatLng(8.1234567, 123.7654321));

void main() {
  testWidgets('the button is not shown without a location provider', (tester) async {
    await _open(tester);
    expect(find.byKey(_useLocation), findsNothing);
  });

  testWidgets('the button is shown with a location provider', (tester) async {
    await _open(tester, location: _fake(_here));
    expect(find.text('Use my current location'), findsOneWidget);
  });

  testWidgets('tapping it fills latitude and longitude with six decimals', (tester) async {
    final provider = _fake(_here);
    await _open(tester, location: provider);
    await tester.tap(find.byKey(_useLocation));
    await tester.pumpAndSettle();
    expect(_text(tester, _lat), '8.123457');
    expect(_text(tester, _lng), '123.765432');
    expect(provider.calls, 1);
  });

  testWidgets('it clears an earlier error message', (tester) async {
    await _open(tester, location: _fake(_here));
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    expect(find.text('Enter the event name.'), findsOneWidget);
    await tester.tap(find.byKey(_useLocation));
    await tester.pumpAndSettle();
    expect(find.text('Enter the event name.'), findsNothing);
  });

  testWidgets('permission denied shows a message and leaves the fields alone', (tester) async {
    await _open(
      tester,
      location: _fake(const LocationReading.failed(LocationStatus.permissionDenied)),
    );
    await tester.enterText(find.byKey(_lat), '1');
    await tester.tap(find.byKey(_useLocation));
    await tester.pumpAndSettle();
    expect(
      find.text('Location permission is needed to use your location.'),
      findsOneWidget,
    );
    expect(_text(tester, _lat), '1');
  });

  testWidgets('location services off shows a message', (tester) async {
    await _open(
      tester,
      location: _fake(const LocationReading.failed(LocationStatus.serviceDisabled)),
    );
    await tester.tap(find.byKey(_useLocation));
    await tester.pumpAndSettle();
    expect(find.text('Turn on location services and try again.'), findsOneWidget);
  });

  testWidgets('a fake location is refused and does not fill the fields', (tester) async {
    await _open(
      tester,
      location: _fake(const LocationReading.failed(LocationStatus.mockedLocation)),
    );
    await tester.tap(find.byKey(_useLocation));
    await tester.pumpAndSettle();
    expect(
      find.text('A fake location was detected. Turn it off and try again.'),
      findsOneWidget,
    );
    expect(_text(tester, _lat), '');
    expect(_text(tester, _lng), '');
  });

  testWidgets('a failure shows a generic message', (tester) async {
    await _open(
      tester,
      location: FakeLocationProvider(_here, throwOnRead: true),
    );
    await tester.tap(find.byKey(_useLocation));
    await tester.pumpAndSettle();
    expect(find.text('Could not get your location. Please try again.'), findsOneWidget);
    expect(_text(tester, _lat), '');
  });

  testWidgets('the button waits while finding the location and asks only once', (tester) async {
    final provider = _GatedLocation();
    await _open(tester, location: provider);
    await tester.tap(find.byKey(_useLocation));
    await tester.pump();
    expect(find.text('Finding your location...'), findsOneWidget);
    expect(tester.widget<OutlinedButton>(find.byKey(_useLocation)).onPressed, isNull);
    expect(tester.widget<FilledButton>(find.byKey(_save)).onPressed, isNull);
    await tester.tap(find.byKey(_useLocation), warnIfMissed: false);
    await tester.pump();
    expect(provider.calls, 1);

    provider.gate.complete(_here);
    await tester.pumpAndSettle();
    expect(find.text('Use my current location'), findsOneWidget);
    expect(_text(tester, _lat), '8.123457');
    expect(tester.widget<FilledButton>(find.byKey(_save)).onPressed, isNotNull);
  });

  testWidgets('a located event can be saved with its coordinates', (tester) async {
    final repo = FakeEventRepository({});
    await _open(
      tester,
      location: _fake(_here),
      repo: repo,
      picks: [_start, _end],
    );
    await tester.enterText(find.byKey(_name), 'Field Day');
    await tester.tap(find.byKey(_useLocation));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pickStartButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('pickEndButton')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(_save));
    await tester.pumpAndSettle();
    final saved = (await repo.listEvents()).single;
    expect(saved.name, 'Field Day');
    expect(saved.center.latitude, 8.123457);
    expect(saved.center.longitude, 123.765432);
  });
}