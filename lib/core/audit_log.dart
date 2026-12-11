import 'package:flutter/foundation.dart';

/// Categories of auditable actions in EventPass.
enum AuditCategory {
  auth('auth'),
  events('events'),
  checkIn('checkIn'),
  security('security');

  const AuditCategory(this.wireValue);
  final String wireValue;

  static AuditCategory fromWire(String raw) => switch (raw) {
        'auth' => AuditCategory.auth,
        'events' => AuditCategory.events,
        'checkIn' => AuditCategory.checkIn,
        'security' => AuditCategory.security,
        _ => throw FormatException('Unknown audit category: $raw'),
      };
}

/// Immutable record of a security-relevant event in EventPass.
class AuditLogEntry {
  const AuditLogEntry({
    required this.id,
    required this.action,
    required this.category,
    required this.actorUid,
    required this.actorEmail,
    required this.details,
    required this.suspicious,
    required this.createdAt,
  });

  final String id;
  final String action;
  final AuditCategory category;
  final String actorUid;
  final String actorEmail;
  final String details;
  final bool suspicious;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        'action': action,
        'category': category.wireValue,
        'actorUid': actorUid,
        'actorEmail': actorEmail,
        'details': details,
        'suspicious': suspicious,
        'createdAt': createdAt.toUtc(),
      };

  static AuditLogEntry fromMap(String id, Map<String, Object?> data) {
    final action = data['action'];
    final categoryRaw = data['category'];
    final actorUid = data['actorUid'];
    final actorEmail = data['actorEmail'];
    final details = data['details'];
    final suspicious = data['suspicious'];
    final createdAt = data['createdAt'];

    if (action is! String || action.trim().isEmpty) {
      throw const FormatException('AuditLogEntry.action must be a non-empty String');
    }
    if (categoryRaw is! String) {
      throw const FormatException('AuditLogEntry.category must be a String');
    }
    if (actorUid is! String) {
      throw const FormatException('AuditLogEntry.actorUid must be a String');
    }
    if (actorEmail is! String) {
      throw const FormatException('AuditLogEntry.actorEmail must be a String');
    }
    if (details is! String) {
      throw const FormatException('AuditLogEntry.details must be a String');
    }
    if (suspicious is! bool) {
      throw const FormatException('AuditLogEntry.suspicious must be a bool');
    }
    if (createdAt is! DateTime) {
      throw const FormatException('AuditLogEntry.createdAt must be a DateTime');
    }

    return AuditLogEntry(
      id: id,
      action: action,
      category: AuditCategory.fromWire(categoryRaw),
      actorUid: actorUid,
      actorEmail: actorEmail,
      details: details,
      suspicious: suspicious,
      createdAt: createdAt,
    );
  }
}

/// Persists and queries audit log entries.
abstract class AuditLogRepository {
  Future<void> record(AuditLogEntry entry);
  Future<List<AuditLogEntry>> listLogs({int limit = 100});
}

/// Records an audit event without failing the caller's primary action.
Future<void> recordAuditBestEffort(
  AuditLogRepository? repository, {
  required String action,
  required AuditCategory category,
  required String actorUid,
  required String actorEmail,
  required String details,
  bool suspicious = false,
  DateTime? now,
}) async {
  if (repository == null) return;
  try {
    await repository.record(
      AuditLogEntry(
        id: '',
        action: action,
        category: category,
        actorUid: actorUid,
        actorEmail: actorEmail,
        details: details.length > 300 ? details.substring(0, 300) : details,
        suspicious: suspicious,
        createdAt: (now ?? DateTime.now()).toUtc(),
      ),
    );
  } catch (e) {
    debugPrint('Audit log write failed: ${e.runtimeType}');
  }
}
