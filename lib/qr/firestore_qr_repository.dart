import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:eventpass/core/firestore_ids.dart';
import 'package:eventpass/qr/qr.dart';
import 'package:eventpass/qr/qr_repository.dart';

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
