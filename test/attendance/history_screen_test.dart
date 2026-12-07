import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/attendance/screens/history_screen.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import '../support/fakes.dart';

class _ScriptedAttendance implements AttendanceRepository {
  _ScriptedAttendance(this._onList);
  final Future<List<Attendance>> Function() _onList;

  @override
  Future<bool> hasCheckedIn({required String eventId, required String studentId}) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<void> save(Attendance attendance) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<List<Attendance>> listForEvent(String eventId) =>
      throw UnimplementedError('not used in this test');

  @override
  Future<List<Attendance>> listForStudent(String studentId) => _onList();
}

Event _event(String id, String name) => Event.fromMap(id, {
      'name': name,
      'lat': 8.15,
      'lng': 123.85,
      'radiusMeters': 100,
      'startsAt': DateTime.utc(2026, 12, 1, 8),
      'endsAt': DateTime.utc(2026, 12, 31, 17),
    });

Attendance _record(String studentId, String eventId, DateTime at) => Attendance(
      eventId: eventId,
      studentId: studentId,
      checkedInAt: at,
      qrToken: 'AAAAAAAAAAAAAAAAAAAAAA',
    );

FakeEventRepository _events() => FakeEventRepository({
      'e1': _event('e1', 'Foundation Day'),
      'e2': _event('e2', 'Science Fair'),
    });

Future<void> _pump(WidgetTester tester, AttendanceRepository attendance) =>
    tester.pumpWidget(MaterialApp(
      home: HistoryScreen(
        studentId: 's1',
        attendance: attendance,
        events: _events(),
      ),
    ));

void main() {
  testWidgets('shows the count and the newest check-in first with names and times', (tester) async {
    final repo = FakeAttendanceRepository();
    repo.saved.addAll([
      _record('s1', 'e1', DateTime(2026, 12, 1, 9, 0)),
      _record('s1', 'e2', DateTime(2026, 12, 2, 14, 30)),
    ]);
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.text('My history'), findsOneWidget);
    expect(find.text('2 events attended'), findsOneWidget);
    final titles = tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((t) => (t.title as Text).data)
        .toList();
    expect(titles, ['Science Fair', 'Foundation Day']);
    expect(find.text('2026-12-02 14:30'), findsOneWidget);
    expect(find.text('2026-12-01 09:00'), findsOneWidget);
  });

  testWidgets('a check-in whose event is gone shows Unknown event', (tester) async {
    final repo = FakeAttendanceRepository();
    repo.saved.add(_record('s1', 'gone', DateTime(2026, 12, 1, 9)));
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.text('Unknown event'), findsOneWidget);
    expect(find.text('1 event attended'), findsOneWidget);
  });

  testWidgets('shows a message when the student has not checked in anywhere', (tester) async {
    await _pump(tester, FakeAttendanceRepository());
    await tester.pumpAndSettle();
    expect(find.text('You have not checked in to any event yet.'), findsOneWidget);
  });

  testWidgets("only this student's check-ins are shown", (tester) async {
    final repo = FakeAttendanceRepository();
    repo.saved.addAll([
      _record('s1', 'e1', DateTime(2026, 12, 1, 9)),
      _record('s2', 'e2', DateTime(2026, 12, 1, 10)),
    ]);
    await _pump(tester, repo);
    await tester.pumpAndSettle();
    expect(find.text('Foundation Day'), findsOneWidget);
    expect(find.text('Science Fair'), findsNothing);
    expect(find.text('1 event attended'), findsOneWidget);
  });

  testWidgets('shows a spinner while loading', (tester) async {
    final completer = Completer<List<Attendance>>();
    await _pump(tester, _ScriptedAttendance(() => completer.future));
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    completer.complete([_record('s1', 'e1', DateTime(2026, 12, 1, 9))]);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('Foundation Day'), findsOneWidget);
  });

  testWidgets('a load failure shows a message and Try again recovers', (tester) async {
    var calls = 0;
    await _pump(tester, _ScriptedAttendance(() async {
      calls++;
      if (calls == 1) throw StateError('boom');
      return [_record('s1', 'e1', DateTime(2026, 12, 1, 9))];
    }));
    await tester.pumpAndSettle();
    expect(find.text('Could not load your history.'), findsOneWidget);
    await tester.tap(find.byKey(const Key('retryButton')));
    await tester.pumpAndSettle();
    expect(find.text('Foundation Day'), findsOneWidget);
    expect(find.text('Could not load your history.'), findsNothing);
  });
}