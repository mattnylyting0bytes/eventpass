import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:eventpass/core/security_incident.dart';

class FirestoreIncidentRepository implements IncidentRepository {
  FirestoreIncidentRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('securityIncidents');

  @override
  Future<void> submit(SecurityIncident incident) async {
    await _collection.add({
      'reporterUid': incident.reporterUid,
      'reporterEmail': incident.reporterEmail,
      'category': incident.category.wireValue,
      'description': incident.description,
      'status': incident.status.wireValue,
      'createdAt': Timestamp.fromDate(incident.createdAt.toUtc()),
    });
  }

  @override
  Future<List<SecurityIncident>> listAll() async {
    final snap = await _collection.orderBy('createdAt', descending: true).get();
    final items = <SecurityIncident>[];
    for (final doc in snap.docs) {
      final raw = doc.data();
      final ts = raw['createdAt'];
      final normalized = <String, Object?>{
        ...raw,
        'createdAt': ts is Timestamp ? ts.toDate() : ts,
      };
      try {
        items.add(SecurityIncident.fromMap(doc.id, normalized));
      } on FormatException catch (e) {
        debugPrint('Skipped incident "${doc.id}": ${e.message}');
      }
    }
    return items;
  }

  @override
  Future<void> updateStatus(String id, IncidentStatus status) async {
    await _collection.doc(id).update({'status': status.wireValue});
  }
}
