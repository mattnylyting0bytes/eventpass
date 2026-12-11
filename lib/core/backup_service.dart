import 'dart:convert';

import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/events/event.dart';
import 'package:eventpass/events/event_repository.dart';

class BackupRestoreResult {
  const BackupRestoreResult({
    required this.restoredEvents,
    required this.skippedEvents,
  });

  final int restoredEvents;
  final int skippedEvents;
}

class BackupExportSummary {
  const BackupExportSummary({
    required this.json,
    required this.eventCount,
    required this.attendanceCount,
  });

  final String json;
  final int eventCount;
  final int attendanceCount;
}

class BackupService {
  BackupService({
    required this.events,
    required this.attendance,
    this.eventCanceller,
    this.now = DateTime.now,
  });

  final EventRepository events;
  final AttendanceRepository attendance;
  final EventCancelRepository? eventCanceller;
  final DateTime Function() now;

  Future<BackupExportSummary> exportBackup() async {
    final allEvents = await events.listEvents();
    final allAttendance = <Attendance>[];
    for (final event in allEvents) {
      final list = await attendance.listForEvent(event.id);
      allAttendance.addAll(list);
    }

    final payload = <String, Object?>{
      'version': 1,
      'exportedAt': now().toUtc().toIso8601String(),
      'events': [
        for (final e in allEvents)
          {
            'id': e.id,
            'name': e.name,
            'lat': e.center.latitude,
            'lng': e.center.longitude,
            'radiusMeters': e.radiusMeters,
            'startsAt': e.startsAt.toUtc().toIso8601String(),
            'endsAt': e.endsAt.toUtc().toIso8601String(),
            'cancelled': e.cancelled,
            if (e.category != null) 'category': e.category,
            if (e.dayLabel != null) 'dayLabel': e.dayLabel,
            if (e.sessionLabel != null) 'sessionLabel': e.sessionLabel,
          },
      ],
      'attendance': [
        for (final a in allAttendance)
          {
            'eventId': a.eventId,
            'studentId': a.studentId,
            'checkedInAt': a.checkedInAt.toUtc().toIso8601String(),
            'qrToken': a.qrToken,
            if (a.studentEmail != null) 'studentEmail': a.studentEmail,
            if (a.recordedByUid != null) 'recordedByUid': a.recordedByUid,
            if (a.checkInMethod != null) 'checkInMethod': a.checkInMethod,
          },
      ],
    };

    return BackupExportSummary(
      json: const JsonEncoder.withIndent('  ').convert(payload),
      eventCount: allEvents.length,
      attendanceCount: allAttendance.length,
    );
  }

  Future<BackupRestoreResult> restoreEventsFromJson(String rawJson) async {
    final decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, Object?>) {
      throw const FormatException('Backup must be a JSON object.');
    }
    if (decoded['version'] != 1) {
      throw const FormatException('Unsupported backup version.');
    }
    final rawEvents = decoded['events'];
    if (rawEvents is! List) {
      throw const FormatException('Backup is missing an events list.');
    }

    var restored = 0;
    var skipped = 0;

    for (final item in rawEvents) {
      if (item is! Map<String, Object?>) {
        skipped++;
        continue;
      }
      try {
        final id = item['id'];
        final name = item['name'];
        final lat = item['lat'];
        final lng = item['lng'];
        final radiusMeters = item['radiusMeters'];
        final startsRaw = item['startsAt'];
        final endsRaw = item['endsAt'];
        if (name is! String ||
            lat is! num ||
            lng is! num ||
            radiusMeters is! num ||
            startsRaw is! String ||
            endsRaw is! String) {
          skipped++;
          continue;
        }
        final parsed = NewEvent.parse(
          name: name,
          latitude: '$lat',
          longitude: '$lng',
          radiusMeters: '$radiusMeters',
          startsAt: DateTime.parse(startsRaw).toUtc(),
          endsAt: DateTime.parse(endsRaw).toUtc(),
          category: item['category'] is String ? item['category'] as String : null,
          dayLabel: item['dayLabel'] is String ? item['dayLabel'] as String : null,
          sessionLabel:
              item['sessionLabel'] is String ? item['sessionLabel'] as String : null,
        );

        final existing = id is String && id.isNotEmpty
            ? await events.getEvent(id)
            : null;
        final Event saved;
        if (existing != null) {
          saved = await events.updateEvent(existing.id, parsed);
        } else {
          saved = await events.createEvent(parsed);
        }

        final cancelled = item['cancelled'];
        if (cancelled is bool &&
            eventCanceller != null &&
            saved.cancelled != cancelled) {
          await eventCanceller!.setCancelled(saved.id, cancelled: cancelled);
        }
        restored++;
      } on FormatException {
        skipped++;
      }
    }

    return BackupRestoreResult(
      restoredEvents: restored,
      skippedEvents: skipped,
    );
  }
}
