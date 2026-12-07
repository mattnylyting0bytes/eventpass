import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eventpass/auth/admin_repository.dart';
import 'package:eventpass/core/firestore_ids.dart';

class FirestoreAdminRepository implements AdminRepository {
  const FirestoreAdminRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Future<bool> isAdmin(String uid) async {
    validateDocId(uid, 'uid');
    final snap = await _db.collection('admins').doc(uid).get();
    return snap.exists;
  }
}