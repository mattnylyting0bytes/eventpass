import 'package:cloud_firestore/cloud_firestore.dart';
import 'admin_repository.dart';
import 'firestore_mapping.dart';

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