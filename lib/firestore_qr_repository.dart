import 'package:cloud_firestore/cloud_firestore.dart';
import 'firestore_mapping.dart';
import 'qr.dart';
import 'qr_repository.dart';

class FirestoreQrTokenRepository implements QrTokenRepository {
  const FirestoreQrTokenRepository(this._db);
  final FirebaseFirestore _db;

  @override
  Future<void> publish({required String eventId, required QrWindow window}) {
    validateDocId(eventId, 'eventId');
    // set() replaces the whole document, so an old `previous` never lingers.
    return _db.collection('qrTokens').doc(eventId).set({
      ...qrWindowToData(window),
      'rotatedAt': FieldValue.serverTimestamp(),
    });
  }
}