import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:eventpass/auth/profile_photo.dart';

/// Firestore-backed [ProfilePhotoRepository] storing base64 thumbnails in
/// `profilePhotos/{uid}`.
class FirestoreProfilePhotoRepository implements ProfilePhotoRepository {
  FirestoreProfilePhotoRepository(this._db);

  final FirebaseFirestore _db;

  CollectionReference<Map<String, dynamic>> get _collection =>
      _db.collection('profilePhotos');

  @override
  Future<Uint8List?> loadPhoto(String uid) async {
    final snap = await _collection.doc(uid).get();
    if (!snap.exists) return null;
    final raw = snap.data()?['photoBase64'];
    if (raw is! String || raw.isEmpty) return null;
    try {
      return base64Decode(raw);
    } on FormatException catch (e) {
      debugPrint('Invalid stored profile photo for "$uid": ${e.message}');
      return null;
    }
  }

  @override
  Future<void> savePhoto(String uid, Uint8List bytes) async {
    final prepared = await prepareProfilePhotoBytes(bytes);
    final encoded = base64Encode(prepared);
    await _collection.doc(uid).set({
      'photoBase64': encoded,
      'updatedAt': Timestamp.fromDate(DateTime.now().toUtc()),
    });
  }

  @override
  Future<void> deletePhoto(String uid) async {
    await _collection.doc(uid).delete();
  }
}
