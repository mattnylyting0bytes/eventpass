import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/screens/attendance_list_screen.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import '../support/fakes.dart';

class _Repo implements AttendanceRepository {
  _Repo(this._onList);
  final Future<List<Attendance>> Function() _onList;

  @override
  Future<bool> hasCheckedIn({required String eventId, required String studentId}) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<void> save(Attendance attendance) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<List<Attendance>> listForEvent(String eventId) => _onList();

  @override
  Future<List<Attendance>> listForStudent(String studentId) =>
      throw UnimplementedError('not used in this test');
}

final Event _event = Event.fromMap('e1', {
  'name': 'Foundation Day',
  'lat': 8.15,
  'lng': 123.85,
  'radiusMeters': 100,
  'startsAt': DateTime.utc(2026, 12, 1, 8),
  'endsAt': DateTime.utc(2026, 12, 1, 17),
});

Attendance _record(String studentId, DateTime at, {String? email}) => Attendance(
      eventId: 'e1',
      studentId: studentId,
      checkedInAt: at,
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
      studentEmail: email,
    );

Future<void> _pump(WidgetTester tester, AttendanceRepository repo) =>
    tester.pumpWidget(MaterialApp(
      home: AttendanceListScreen(event: _event, attendance: repo),
    ));

void main() {
  testWidgets('shows the event name, the count and the newest check-in first', (tester) async {
    final repo = FakeAttendanceRepository();
    repo.saved.addAll([
      _record('s1', DateTime(2026, 12, 1, 9, 0, 0), email: 'ana@school.edu'),
      _record('s2', DateTime(2026, 12, 1, 9, 5, 30), email: 'ben@school.edu'),
    ]);
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.text('Foundation Day'), findsOneWidget);
    expect(find.text('2 checked in'), findsOneWidget);
    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title as Text).data)
        .toList();
    expect(titles, ['ben@school.edu', 'ana@school.edu']);
    expect(find.text('2026-12-01 09:05:30'), findsOneWidget);
  });

  testWidgets('a record with no email shows a short student label', (tester) async {
    final repo = FakeAttendanceRepository();
    repo.saved.add(_record('abcdefgh12345678', DateTime(2026, 12, 1, 9)));
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.text('Student abcdefgh'), findsOneWidget);
  });

  testWidgets('shows a message when nobody has checked in', (tester) async {
    await _pump(tester, FakeAttendanceRepository());
    await tester.pumpAndSettle();
    expect(find.text('Nobody has checked in yet.'), findsOneWidget);
  });

  testWidgets('shows a spinner while loading', (tester) async {
    final completer = Completer<List<Attendance>>();
    await _pump(tester, _Repo(() => completer.future));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    completer.complete([_record('s1', DateTime(2026, 12, 1, 9), email: 'ana@school.edu')]);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('ana@school.edu'), findsOneWidget);
  });

  testWidgets('a load failure shows a message and Try again recovers', (tester) async {
    var calls = 0;
    await _pump(tester, _Repo(() async {
      calls++;
      if (calls == 1) throw StateError('boom');
      return [_record('s1', DateTime(2026, 12, 1, 9), email: 'ana@school.edu')];
    }));
    await tester.pumpAndSettle();
    expect(find.text('Could not load attendance.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('retryButton')));
    await tester.pumpAndSettle();
    expect(find.text('ana@school.edu'), findsOneWidget);
    expect(find.text('Could not load attendance.'), findsNothing);
  });

  testWidgets('Refresh shows a check-in that arrived after the screen opened', (tester) async {
    final repo = FakeAttendanceRepository();
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.text('Nobody has checked in yet.'), findsOneWidget);

    repo.saved.add(_record('s1', DateTime(2026, 12, 1, 9), email: 'ana@school.edu'));
    await tester.tap(find.byKey(const Key('refreshButton')));
    await tester.pumpAndSettle();
    expect(find.text('ana@school.edu'), findsOneWidget);
    expect(find.text('1 checked in'), findsOneWidget);
  });

  testWidgets('only records for this event are listed', (tester) async {
    final repo = FakeAttendanceRepository();
    repo.saved.addAll([
      _record('s1', DateTime(2026, 12, 1, 9), email: 'ana@school.edu'),
      Attendance(
        eventId: 'other',
        studentId: 's2',
        checkedInAt: DateTime(2026, 12, 1, 9),
        qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
        studentEmail: 'ben@school.edu',
      ),
    ]);
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.text('ana@school.edu'), findsOneWidget);
    expect(find.text('ben@school.edu'), findsNothing);
  });
}