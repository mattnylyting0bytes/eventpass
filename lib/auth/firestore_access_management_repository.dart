import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:eventpass/auth/access_management.dart';

class FirestoreAccessManagementRepository implements AccessManagementRepository {
  FirestoreAccessManagementRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _users =>
      _db.collection('users');
  CollectionReference<Map<String, dynamic>> get _admins =>
      _db.collection('admins');

  @override
  Future<void> syncOwnProfile({
    required String uid,
    required String email,
  }) async {
    final docRef = _users.doc(uid);
    final snap = await docRef.get();
    final now = Timestamp.fromDate(DateTime.now().toUtc());
    if (!snap.exists) {
      final adminSnap = await _admins.doc(uid).get();
      await docRef.set({
        'email': email,
        'role': adminSnap.exists ? 'admin' : 'student',
        'disabled': false,
        'updatedAt': now,
      });
    } else {
      await docRef.update({
        'email': email,
        'updatedAt': now,
      });
    }
  }

  @override
  Future<bool> isDisabled(String uid) async {
    final snap = await _users.doc(uid).get();
    if (!snap.exists) return false;
    final data = snap.data();
    return data?['disabled'] == true;
  }

  @override
  Future<List<UserAccessRecord>> listUsers() async {
    final snap = await _users.orderBy('email').get();
    final records = <UserAccessRecord>[];
    for (final doc in snap.docs) {
      final raw = doc.data();
      final ts = raw['updatedAt'];
      final normalized = <String, Object?>{
        ...raw,
        'updatedAt': ts is Timestamp ? ts.toDate() : ts,
      };
      try {
        records.add(UserAccessRecord.fromMap(doc.id, normalized));
      } on FormatException catch (e) {
        debugPrint('Skipped user record "${doc.id}": ${e.message}');
      }
    }
    return records;
  }

  @override
  Future<void> setRole({required String uid, required String role}) async {
    if (role != 'student' && role != 'admin') {
      throw ArgumentError.value(role, 'role', 'Must be student or admin');
    }
    final batch = _db.batch();
    batch.update(_users.doc(uid), {
      'role': role,
      'updatedAt': Timestamp.fromDate(DateTime.now().toUtc()),
    });
    if (role == 'admin') {
      batch.set(_admins.doc(uid), {'role': 'admin'});
    } else {
      batch.delete(_admins.doc(uid));
    }
    await batch.commit();
  }

  @override
  Future<void> setDisabled({
    required String uid,
    required bool disabled,
  }) async {
    await _users.doc(uid).update({
      'disabled': disabled,
      'updatedAt': Timestamp.fromDate(DateTime.now().toUtc()),
    });
  }
}
