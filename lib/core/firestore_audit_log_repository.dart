import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:eventpass/core/audit_log.dart';

/// Firestore-backed [AuditLogRepository] storing records in `auditLogs`.
class FirestoreAuditLogRepository implements AuditLogRepository {
  FirestoreAuditLogRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('auditLogs');

  @override
  Future<void> record(AuditLogEntry entry) async {
    await _collection.add({
      'action': entry.action,
      'category': entry.category.wireValue,
      'actorUid': entry.actorUid,
      'actorEmail': entry.actorEmail,
      'details': entry.details,
      'suspicious': entry.suspicious,
      'createdAt': Timestamp.fromDate(entry.createdAt.toUtc()),
    });
  }

  @override
  Future<List<AuditLogEntry>> listLogs({int limit = 100}) async {
    final snap = await _collection
        .orderBy('createdAt', descending: true)
        .limit(limit)
        .get();
    final entries = <AuditLogEntry>[];
    for (final doc in snap.docs) {
      final raw = doc.data();
      final ts = raw['createdAt'];
      final normalized = <String, Object?>{
        ...raw,
        'createdAt': ts is Timestamp ? ts.toDate() : ts,
      };
      try {
        entries.add(AuditLogEntry.fromMap(doc.id, normalized));
      } on FormatException catch (e) {
        debugPrint('Skipped audit log "${doc.id}": ${e.message}');
      }
    }
    return entries;
  }
}
