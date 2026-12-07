import 'package:eventpass/attendance/attendance.dart';
import 'package:eventpass/attendance/attendance_repository.dart';
import 'package:eventpass/attendance/check_in.dart';
import 'package:eventpass/codes/single_use_code.dart';
import 'package:eventpass/codes/single_use_code_repository.dart';
import 'package:eventpass/core/geofence.dart';
import 'package:eventpass/events/event_repository.dart';
import 'package:eventpass/qr/qr.dart';

final RegExp _emailPattern = RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$');

/// Builds a deterministic, Firestore-safe student ID for a classmate who
/// checked in without a smartphone.
String buddyStudentId(String email) {
  final clean = email.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9._-]'), '_');
  return 'buddy_$clean';
}

class CheckInService {
  const CheckInService({
    required this._events,
    required this._attendance,
    this.codes,
  });

  final EventRepository _events;
  final AttendanceRepository _attendance;
  final SingleUseCodeRepository? codes;

  /// [studentEmail] is saved with the record so the admin can see who checked
  /// in. A blank email counts as none.
  Future<CheckInResult> checkIn({
    required String eventId,
    required String studentId,
    required String qrToken,
    required LatLng position,
    required DateTime now,
    String? studentEmail,
  }) async {
    if (eventId.trim().isEmpty) {
      throw ArgumentError.value(eventId, 'eventId', 'Must not be blank');
    }
    if (studentId.trim().isEmpty) {
      throw ArgumentError.value(studentId, 'studentId', 'Must not be blank');
    }
    if (!isValidQrToken(qrToken)) {
      throw ArgumentError('qrToken is malformed');
    }

    final event = await _events.getEvent(eventId);
    if (event == null) return CheckInResult.eventNotFound;

    final decision = decideCheckIn(event: event, position: position, now: now);
    if (decision != CheckInResult.success) return decision;

    if (await _attendance.hasCheckedIn(eventId: eventId, studentId: studentId)) {
      return CheckInResult.alreadyCheckedIn;
    }

    final email = studentEmail?.trim();
    try {
      await _attendance.save(Attendance(
        eventId: eventId,
        studentId: studentId,
        checkedInAt: now,
        qrToken: qrToken,
        studentEmail: (email == null || email.isEmpty) ? null : email,
      ));
    } on AttendanceRejectedException {
      return CheckInResult.rejected;
    }
    return CheckInResult.success;
  }

  /// Checks in a signed-in student using a single-use code slip and GPS.
  Future<CheckInResult> checkInWithCode({
    required String eventId,
    required String studentId,
    required String code,
    required LatLng position,
    required DateTime now,
    String? studentEmail,
  }) async {
    final normalized = normalizeSingleUseCode(code);
    if (!isValidSingleUseCode(normalized)) {
      return CheckInResult.invalidCode;
    }
    final codeRepo = codes;
    if (codeRepo == null) return CheckInResult.invalidCode;

    final event = await _events.getEvent(eventId);
    if (event == null) return CheckInResult.eventNotFound;

    final decision = decideCheckIn(event: event, position: position, now: now);
    if (decision != CheckInResult.success) return decision;

    if (await _attendance.hasCheckedIn(eventId: eventId, studentId: studentId)) {
      return CheckInResult.alreadyCheckedIn;
    }

    final cleanEmail = studentEmail?.trim();
    final effectiveEmail =
        (cleanEmail == null || cleanEmail.isEmpty) ? studentId : cleanEmail;

    try {
      await codeRepo.redeem(
        eventId: eventId,
        code: normalized,
        studentEmail: effectiveEmail,
        now: now,
      );
    } on CodeNotFoundException {
      return CheckInResult.invalidCode;
    } on CodeAlreadyUsedException {
      return CheckInResult.codeAlreadyUsed;
    }

    try {
      await _attendance.save(Attendance(
        eventId: eventId,
        studentId: studentId,
        checkedInAt: now,
        qrToken: normalized,
        studentEmail:
            (cleanEmail == null || cleanEmail.isEmpty) ? null : cleanEmail,
        checkInMethod: 'code',
      ));
    } on AttendanceRejectedException {
      return CheckInResult.rejected;
    }
    return CheckInResult.success;
  }

  /// Records attendance for a classmate who has no smartphone, using the
  /// host device's GPS and either a single-use code or a live QR token.
  Future<CheckInResult> checkInBuddy({
    required String eventId,
    required String recordedByUid,
    required String classmateEmail,
    required LatLng position,
    required DateTime now,
    String? qrToken,
    String? singleUseCode,
  }) async {
    final cleanEmail = classmateEmail.trim().toLowerCase();
    if (!_emailPattern.hasMatch(cleanEmail) || cleanEmail.length > 254) {
      return CheckInResult.invalidEmail;
    }

    final event = await _events.getEvent(eventId);
    if (event == null) return CheckInResult.eventNotFound;

    final decision = decideCheckIn(event: event, position: position, now: now);
    if (decision != CheckInResult.success) return decision;

    final studentId = buddyStudentId(cleanEmail);
    if (await _attendance.hasCheckedIn(eventId: eventId, studentId: studentId)) {
      return CheckInResult.alreadyCheckedIn;
    }

    String tokenValue;
    String method;
    if (singleUseCode != null) {
      final normalized = normalizeSingleUseCode(singleUseCode);
      if (!isValidSingleUseCode(normalized)) {
        return CheckInResult.invalidCode;
      }
      final codeRepo = codes;
      if (codeRepo == null) return CheckInResult.invalidCode;
      try {
        await codeRepo.redeem(
          eventId: eventId,
          code: normalized,
          studentEmail: cleanEmail,
          now: now,
        );
      } on CodeNotFoundException {
        return CheckInResult.invalidCode;
      } on CodeAlreadyUsedException {
        return CheckInResult.codeAlreadyUsed;
      }
      tokenValue = normalized;
      method = 'code';
    } else if (qrToken != null && isValidQrToken(qrToken)) {
      tokenValue = qrToken;
      method = 'qr';
    } else {
      return CheckInResult.invalidCode;
    }

    try {
      await _attendance.save(Attendance(
        eventId: eventId,
        studentId: studentId,
        checkedInAt: now,
        qrToken: tokenValue,
        studentEmail: cleanEmail,
        recordedByUid: recordedByUid,
        checkInMethod: method,
      ));
    } on AttendanceRejectedException {
      return CheckInResult.rejected;
    }
    return CheckInResult.success;
  }
}
